-- Path: src/ServerScriptService/MatchManager.lua
-- ClassName: ModuleScript

local MatchManager = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))

-- The human player is always passed as p1, regardless of which physical seat they sit
-- in -- human-vs-bot is the only match mode now. The bot never touches
-- EvaluateClickScore/GetNeedleAngle/GetTargetAngle at all -- it rolls a weighted outcome
-- directly (weights vary by difficulty, see SharedMath.GetBotWeightsForDifficulty), so
-- none of the real scoring math is exercised by bot mode and there is zero risk of the
-- bot silently masking a real timing bug.
--
-- BOT_USER_ID is sent as p2Id in SyncMatchStart purely as inert placeholder data --
-- clients are told isBotMatch/isBotWinner explicitly (see SyncMatchStart/SyncMatchEnd
-- below) and never compare a UserId against this constant to decide anything. That is
-- deliberate: Roblox Studio's local-server multiplayer test tool assigns real test
-- clients negative UserIds (-1, -2, -3, ...), so a negative sentinel checked by
-- equality WOULD eventually collide with a real (test) player's actual UserId. Do not
-- reintroduce an `== BOT_USER_ID` check anywhere -- that is exactly the bug this
-- constant's value used to cause.
local BOT_USER_ID = -1

local function BotDecideScore(difficulty: string): number
    local weights = SharedMath.GetBotWeightsForDifficulty(difficulty)
    local totalWeight = 0
    for _, entry in ipairs(weights) do
        totalWeight += entry.weight
    end
    local roll = math.random(1, totalWeight)
    local cumulative = 0
    for _, entry in ipairs(weights) do
        cumulative += entry.weight
        if roll <= cumulative then
            return entry.score
        end
    end
    return SharedMath.SCORE_SKIP
end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SubmitClick = Remotes:WaitForChild("SubmitClick") :: RemoteEvent
local SyncMatchStart = Remotes:WaitForChild("SyncMatchStart") :: RemoteEvent
local SyncMomentum = Remotes:WaitForChild("SyncMomentum") :: RemoteEvent
local SyncMatchEnd = Remotes:WaitForChild("SyncMatchEnd") :: RemoteEvent

local MatchStartTime = 0
local MasterSeed = 0
local CurrentRotationId = 0
local MatchMomentum = 0
local TurnQueue: { [number]: { [number]: number } } = {}
local ActivePlayer1: Player? = nil
local IsMatchRunning = false
local MatchAborted = false
-- Guards the module-level state above from a dying RunMatch coroutine (still in its
-- post-loop tail: computing the winner, firing SyncMatchEnd, then a 2s wait) writing
-- over a NEWER match's state. SeatManager can re-enable the seat and start a new
-- RunMatch as little as 0.5s after a fault-abort, well before that tail finishes.
-- Every point after the loop where this coroutine is about to touch shared state or
-- fire a network event re-checks its own token against the current one first.
local CurrentMatchToken = 0

local Player1Streak = 0
local Player2Streak = 0
local RotationWindows: { [number]: { start: number, duration: number } } = {}

local function GetRotationWindow(rotationId: number): { start: number, duration: number }?
    local window = RotationWindows[rotationId]
    if window then
        return window
    end
    if rotationId == CurrentRotationId + 1 then
        local current = RotationWindows[CurrentRotationId]
        if current then
            return {
                start = current.start + current.duration,
                duration = SharedMath.GetRotationDuration(Player1Streak),
            }
        end
    end
    return nil
end

local function EvaluateClickScore(player: Player, rotationId: number, recvTime: number): number
    local rawPing = player:GetNetworkPing()
    local oneWayLatency = math.clamp(rawPing / 2, 0, SharedMath.MAX_PING_COMPENSATION)
    local estimatedClickTime = recvTime - oneWayLatency

    local window = GetRotationWindow(rotationId)
    if not window then
        return SharedMath.SCORE_MISS
    end

    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, rotationId)
    local needleAngle = SharedMath.GetNeedleAngle(estimatedClickTime, window.start, window.duration)

    return SharedMath.ScoreFromNeedle(needleAngle, targetAngle, Player1Streak, Player2Streak)
end

SubmitClick.OnServerEvent:Connect(function(player: Player, rotationId: any)
    if not IsMatchRunning then
        return
    end
    if player ~= ActivePlayer1 then
        return
    end

    if typeof(rotationId) ~= "number" or rotationId ~= math.floor(rotationId) or rotationId < 1 then
        return
    end

    if rotationId < CurrentRotationId or rotationId > CurrentRotationId + 1 then
        return
    end

    local window = GetRotationWindow(rotationId)
    if not window then
        return
    end
    local rotStartTime = window.start
    local rotEndTime = window.start + window.duration
    local recvTime = Workspace:GetServerTimeNow()

    if recvTime < (rotStartTime - SharedMath.JITTER_TOLERANCE) or recvTime > (rotEndTime + SharedMath.PING_BUFFER) then
        return
    end

    TurnQueue[rotationId] = TurnQueue[rotationId] or {}
    if TurnQueue[rotationId][player.UserId] ~= nil then
        return
    end

    TurnQueue[rotationId][player.UserId] = EvaluateClickScore(player, rotationId, recvTime)
end)

function MatchManager.AbortMatch()
    MatchAborted = true
    IsMatchRunning = false
end

function MatchManager.RunMatch(humanPlayer: Player, botDifficulty: string, tablePos: Vector3)
    CurrentMatchToken += 1
    local myToken = CurrentMatchToken

    ActivePlayer1 = humanPlayer
    MatchMomentum = 0
    Player1Streak = 0
    Player2Streak = 0
    CurrentRotationId = 1
    MasterSeed = Random.new():NextInteger(1, 1000000)
    TurnQueue = {}
    RotationWindows = {}
    IsMatchRunning = true
    MatchAborted = false

    local winMargin = SharedMath.GetWinMargin(botDifficulty)

    MatchStartTime = Workspace:GetServerTimeNow() + 3.0
    RotationWindows[1] = {
        start = MatchStartTime,
        duration = SharedMath.GetRotationDuration(0),
    }
    SyncMatchStart:FireAllClients(
        MatchStartTime,
        MasterSeed,
        humanPlayer.UserId,
        BOT_USER_ID,
        true,
        tablePos,
        winMargin
    )
    task.wait(3.0)

    while IsMatchRunning and myToken == CurrentMatchToken do
        local window = RotationWindows[CurrentRotationId]
        if not window then
            break
        end
        local rotEndTime = window.start + window.duration
        local timeUntilBatch = (rotEndTime + SharedMath.PING_BUFFER) - Workspace:GetServerTimeNow()

        if timeUntilBatch > 0 then
            task.wait(timeUntilBatch)
        end

        if not IsMatchRunning or myToken ~= CurrentMatchToken then
            break
        end

        local queue = TurnQueue[CurrentRotationId] or {}
        local p1Score = queue[humanPlayer.UserId] or SharedMath.SCORE_MISS
        local p2Score = SharedMath.ClampScoreToOpenZones(BotDecideScore(botDifficulty), Player1Streak, Player2Streak)
        Player2Streak = SharedMath.NextStreak(Player2Streak, p2Score)

        Player1Streak = SharedMath.NextStreak(Player1Streak, p1Score)

        local deltaM = SharedMath.ExchangeDelta(p1Score, p2Score)
        MatchMomentum = math.clamp(MatchMomentum + deltaM, SharedMath.MIN_MOMENTUM, SharedMath.MAX_MOMENTUM)

        SyncMomentum:FireAllClients(MatchMomentum, Player1Streak, Player2Streak, p1Score, p2Score)
        TurnQueue[CurrentRotationId] = nil

        if math.abs(MatchMomentum) >= winMargin or CurrentRotationId >= SharedMath.MAX_MATCH_ROTATIONS then
            break
        end
        CurrentRotationId += 1
        RotationWindows[CurrentRotationId] = {
            start = window.start + window.duration,
            duration = SharedMath.GetRotationDuration(Player1Streak),
        }
    end

    -- A newer RunMatch call has already taken over the shared state -- abandon this
    -- coroutine's tail silently rather than firing a stale SyncMatchEnd or clobbering
    -- the new match's data.
    if myToken ~= CurrentMatchToken then
        return
    end

    if MatchAborted then
        SyncMatchEnd:FireAllClients(0, false, true)
        IsMatchRunning = false
        ActivePlayer1 = nil
        TurnQueue = {}
        return
    end

    -- winnerId is either the human's UserId or 0 (draw / bot win) -- never BOT_USER_ID.
    -- isBotWinner is the sole signal for "the bot won"; clients must check it before
    -- ever comparing winnerId to their own UserId (see the module-level comment above
    -- on why an equality check against BOT_USER_ID is unsafe).
    local winnerId = 0
    local isBotWinner = false
    if MatchMomentum > 0 then
        winnerId = humanPlayer.UserId
    elseif MatchMomentum < 0 then
        isBotWinner = true
    end

    SyncMatchEnd:FireAllClients(winnerId, isBotWinner, false)
    task.wait(2.0) -- Allow time for the end-match banner to render before unseating

    if myToken ~= CurrentMatchToken then
        return
    end -- re-check: a new match could have started during the 2s wait

    IsMatchRunning = false
    ActivePlayer1 = nil
    TurnQueue = {}
end

return MatchManager

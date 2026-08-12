-- Path: src/ServerScriptService/MatchManager.lua
-- ClassName: ModuleScript

local MatchManager = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))

-- Debug-only: lets `p2` be omitted so one real player can solo-test against a
-- scripted opponent instead of needing a second Studio client every iteration.
-- The bot never touches EvaluateClickScore/GetNeedleAngle/GetTargetAngle at all --
-- it rolls a weighted outcome directly, so none of the real scoring math is
-- exercised by bot mode and there is zero risk of the bot silently masking a real
-- timing bug.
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
local BOT_SCORE_WEIGHTS = {
    { score = SharedMath.SCORE_PERFECT, weight = 30 },
    { score = SharedMath.SCORE_GOOD, weight = 40 },
    { score = SharedMath.SCORE_MISS, weight = 20 },
    { score = SharedMath.SCORE_SKIP, weight = 10 },
}

local function BotDecideScore(): number
    local totalWeight = 0
    for _, entry in ipairs(BOT_SCORE_WEIGHTS) do
        totalWeight += entry.weight
    end
    local roll = math.random(1, totalWeight)
    local cumulative = 0
    for _, entry in ipairs(BOT_SCORE_WEIGHTS) do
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
local ActivePlayer2: Player? = nil
local IsMatchRunning = false
-- Guards the module-level state above from a dying RunMatch coroutine (still in its
-- post-loop tail: computing the winner, firing SyncMatchEnd, then a 2s wait) writing
-- over a NEWER match's state. SeatManager can re-enable the seat and start a new
-- RunMatch as little as 0.5s after a fault-abort, well before that tail finishes.
-- Every point after the loop where this coroutine is about to touch shared state or
-- fire a network event re-checks its own token against the current one first.
local CurrentMatchToken = 0

local function EvaluateClickScore(player: Player, rotationId: number, recvTime: number): number
    local rawPing = player:GetNetworkPing()
    local oneWayLatency = math.clamp(rawPing / 2, 0, SharedMath.MAX_PING_COMPENSATION)
    local estimatedClickTime = recvTime - oneWayLatency

    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, rotationId)
    local needleAngle = SharedMath.GetNeedleAngle(estimatedClickTime, MatchStartTime)
    local angularDistance = SharedMath.GetShortestAngularDistance(needleAngle, targetAngle)

    if angularDistance <= (SharedMath.ZONE_WIDTH_PERFECT / 2) then
        return SharedMath.SCORE_PERFECT
    elseif angularDistance <= (SharedMath.ZONE_WIDTH_GOOD / 2) then
        return SharedMath.SCORE_GOOD
    else
        return SharedMath.SCORE_MISS
    end
end

SubmitClick.OnServerEvent:Connect(function(player: Player, rotationId: any)
    if not IsMatchRunning then
        return
    end
    if player ~= ActivePlayer1 and player ~= ActivePlayer2 then
        return
    end

    if typeof(rotationId) ~= "number" or rotationId ~= math.floor(rotationId) or rotationId < 1 then
        return
    end

    if rotationId < CurrentRotationId or rotationId > CurrentRotationId + 1 then
        return
    end

    local rotStartTime = MatchStartTime + ((rotationId - 1) * SharedMath.ROTATION_DURATION)
    local rotEndTime = rotStartTime + SharedMath.ROTATION_DURATION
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
    IsMatchRunning = false
end

function MatchManager.RunMatch(p1: Player, p2: Player?, tablePos: Vector3)
    assert(p2 ~= nil or RunService:IsStudio(), "MatchManager: bot mode (p2 = nil) is Studio-only")
    local isBotMatch = p2 == nil

    CurrentMatchToken += 1
    local myToken = CurrentMatchToken

    ActivePlayer1 = p1
    ActivePlayer2 = p2
    MatchMomentum = 0
    CurrentRotationId = 1
    MasterSeed = Random.new():NextInteger(1, 1000000)
    TurnQueue = {}
    IsMatchRunning = true

    MatchStartTime = Workspace:GetServerTimeNow() + 3.0
    local p2UserId = if isBotMatch then BOT_USER_ID else (p2 :: Player).UserId
    SyncMatchStart:FireAllClients(MatchStartTime, MasterSeed, p1.UserId, p2UserId, isBotMatch, tablePos)
    task.wait(3.0)

    while IsMatchRunning and myToken == CurrentMatchToken do
        local rotEndTime = MatchStartTime + (CurrentRotationId * SharedMath.ROTATION_DURATION)
        local timeUntilBatch = (rotEndTime + SharedMath.PING_BUFFER) - Workspace:GetServerTimeNow()

        if timeUntilBatch > 0 then
            task.wait(timeUntilBatch)
        end

        if not IsMatchRunning or myToken ~= CurrentMatchToken then
            break
        end

        local queue = TurnQueue[CurrentRotationId] or {}
        local p1Score = queue[p1.UserId] or SharedMath.SCORE_SKIP
        local p2Score = if isBotMatch then BotDecideScore() else (queue[(p2 :: Player).UserId] or SharedMath.SCORE_SKIP)

        local deltaM = p1Score - p2Score
        MatchMomentum = math.clamp(MatchMomentum + deltaM, SharedMath.MIN_MOMENTUM, SharedMath.MAX_MOMENTUM)

        SyncMomentum:FireAllClients(MatchMomentum)
        TurnQueue[CurrentRotationId] = nil

        if
            math.abs(MatchMomentum) >= SharedMath.MAX_MOMENTUM
            or CurrentRotationId >= SharedMath.MAX_MATCH_ROTATIONS
        then
            break
        end
        CurrentRotationId += 1
    end

    -- A newer RunMatch call has already taken over the shared state -- abandon this
    -- coroutine's tail silently rather than firing a stale SyncMatchEnd or clobbering
    -- the new match's data.
    if myToken ~= CurrentMatchToken then
        return
    end

    -- winnerId is either a real UserId or 0 (draw / bot win) -- never BOT_USER_ID.
    -- isBotWinner is the sole signal for "the bot won"; clients must check it before
    -- ever comparing winnerId to their own UserId (see the module-level comment above
    -- on why an equality check against BOT_USER_ID is unsafe).
    local winnerId = 0
    local isBotWinner = false
    if MatchMomentum > 0 then
        winnerId = p1.UserId
    elseif MatchMomentum < 0 then
        if isBotMatch then
            isBotWinner = true
        else
            winnerId = (p2 :: Player).UserId
        end
    end

    SyncMatchEnd:FireAllClients(winnerId, isBotWinner)
    task.wait(2.0) -- Allow time for the end-match banner to render before unseating

    if myToken ~= CurrentMatchToken then
        return
    end -- re-check: a new match could have started during the 2s wait

    IsMatchRunning = false
    ActivePlayer1 = nil
    ActivePlayer2 = nil
    TurnQueue = {}
end

return MatchManager

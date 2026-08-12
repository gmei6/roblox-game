-- Path: src/ServerScriptService/SeatManager.lua
-- ClassName: ModuleScript

local SeatManager = {}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchManager = require(ServerScriptService:WaitForChild("MatchManager"))
local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))

local WrestleTable = Workspace:WaitForChild("WrestleTable")
local SeatP2 = WrestleTable:WaitForChild("Seat_Player2") :: Seat
local PromptP2 = SeatP2:WaitForChild("ProximityPrompt") :: ProximityPrompt

local EasyMarker = WrestleTable:WaitForChild("EasyMarker") :: BasePart
local MediumMarker = WrestleTable:WaitForChild("MediumMarker") :: BasePart
local HardMarker = WrestleTable:WaitForChild("HardMarker") :: BasePart
local EasyClickDetector = EasyMarker:WaitForChild("ClickDetector") :: ClickDetector
local MediumClickDetector = MediumMarker:WaitForChild("ClickDetector") :: ClickDetector
local HardClickDetector = HardMarker:WaitForChild("ClickDetector") :: ClickDetector

-- CanTouch=false alone does not suppress Roblox's built-in auto-sit-on-touch --
-- confirmed against Roblox's own Seat docs ("when a character touches an ENABLED
-- Seat...") and a devforum report that Seat:Sit() (used below, via the ProximityPrompt
-- flow) still works normally even while Disabled. Set once, permanently: this project
-- never wants touch-to-sit, only the scripted ProximityPrompt -> Seat:Sit() path.
SeatP2.CanTouch = false
SeatP2.Disabled = true

local MatchActive = false
local matchConnections: { RBXScriptConnection } = {}

local DIFFICULTY_MARKER_SELECTED_COLOR = Color3.fromRGB(80, 200, 120)
local DIFFICULTY_MARKER_UNSELECTED_COLOR = Color3.fromRGB(51, 51, 61)

-- Shared, world-visible "next match difficulty" -- there is only ever one match on this
-- table at a time, so the three ground markers control a single global setting rather
-- than a per-player choice. Whoever clicks last sets it; whoever sits next plays it.
local NextBotDifficulty: string = SharedMath.BOT_DIFFICULTY_MEDIUM

local function UpdateDifficultyMarkerColors()
    EasyMarker.Color = if NextBotDifficulty == SharedMath.BOT_DIFFICULTY_EASY
        then DIFFICULTY_MARKER_SELECTED_COLOR
        else DIFFICULTY_MARKER_UNSELECTED_COLOR
    MediumMarker.Color = if NextBotDifficulty == SharedMath.BOT_DIFFICULTY_MEDIUM
        then DIFFICULTY_MARKER_SELECTED_COLOR
        else DIFFICULTY_MARKER_UNSELECTED_COLOR
    HardMarker.Color = if NextBotDifficulty == SharedMath.BOT_DIFFICULTY_HARD
        then DIFFICULTY_MARKER_SELECTED_COLOR
        else DIFFICULTY_MARKER_UNSELECTED_COLOR
end

local function SetNextBotDifficulty(difficulty: string)
    NextBotDifficulty = difficulty
    UpdateDifficultyMarkerColors()
end

local function SetPlayerControlsLocked(player: Player?, lock: boolean)
    if not player or not player.Character then
        return
    end
    local char = player.Character
    local humanoid = char:FindFirstChildOfClass("Humanoid")

    if humanoid then
        humanoid.WalkSpeed = lock and 0 or 16
        humanoid.JumpPower = lock and 0 or 50
        humanoid.JumpHeight = lock and 0 or 7.2
        humanoid.AutoRotate = not lock
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not lock)
    end
end

local function DisconnectMatchListeners()
    for _, conn in ipairs(matchConnections) do
        conn:Disconnect()
    end
    table.clear(matchConnections)
end

local function CleanupMatch(p1: Player?)
    MatchActive = false
    DisconnectMatchListeners()

    SetPlayerControlsLocked(p1, false)

    if p1 and p1.Character then
        local h1 = p1.Character:FindFirstChildOfClass("Humanoid")
        if h1 then
            h1.Sit = false
        end
    end

    task.wait(0.5)
    PromptP2.Enabled = true
end

local function AttachLifecycleGuards(p1: Player)
    local function onFault()
        if MatchActive then
            MatchManager.AbortMatch()
            CleanupMatch(p1)
        end
    end

    table.insert(
        matchConnections,
        Players.PlayerRemoving:Connect(function(player)
            if player == p1 then
                onFault()
            end
        end)
    )

    -- Catch un-sitting faults mid-match
    table.insert(
        matchConnections,
        SeatP2:GetPropertyChangedSignal("Occupant"):Connect(function()
            if MatchActive and SeatP2.Occupant == nil then
                onFault()
            end
        end)
    )

    if p1.Character then
        local hum = p1.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            table.insert(matchConnections, hum.Died:Connect(onFault))
        end
        table.insert(
            matchConnections,
            p1.Character.AncestryChanged:Connect(function(_, parent)
                if not parent then
                    onFault()
                end
            end)
        )
    end
    table.insert(matchConnections, p1.CharacterRemoving:Connect(onFault))
end

local function HandlePromptTrigger(seat: Seat, player: Player)
    if MatchActive or seat.Occupant ~= nil then
        return
    end
    local char = player.Character
    if not char then
        return
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 and not hum.Sit then
        seat:Sit(hum)
    end
end

local function TryStartBotMatch(p1: Player, botDifficulty: string)
    if MatchActive then
        return
    end
    local hum2 = SeatP2.Occupant
    if not hum2 or Players:GetPlayerFromCharacter(hum2.Parent) ~= p1 then
        return
    end

    MatchActive = true

    PromptP2.Enabled = false

    SetPlayerControlsLocked(p1, true)
    AttachLifecycleGuards(p1)

    local tableTop = WrestleTable:FindFirstChild("TableTop") :: BasePart?
    local tablePos = tableTop and tableTop.Position or Vector3.new(0, 3.5, 0)

    task.spawn(function()
        MatchManager.RunMatch(p1, botDifficulty, tablePos)
        if MatchActive then
            CleanupMatch(p1)
        end
    end)
end

-- Sitting is the only trigger left -- the difficulty was already chosen (or defaulted
-- to Medium) via the ground markers before the player ever sat down, so pressing E
-- starts the match immediately. MatchManager.RunMatch handles its own 3-2-1 countdown.
local function HandleSeat2OccupancyChanged()
    if MatchActive then
        return
    end

    local hum2 = SeatP2.Occupant
    if not hum2 then
        return
    end

    local player = Players:GetPlayerFromCharacter(hum2.Parent)
    if not player or player.Parent ~= Players then
        return
    end

    TryStartBotMatch(player, NextBotDifficulty)
end

function SeatManager.Init()
    PromptP2.Triggered:Connect(function(player)
        HandlePromptTrigger(SeatP2, player)
    end)
    SeatP2:GetPropertyChangedSignal("Occupant"):Connect(HandleSeat2OccupancyChanged)

    EasyClickDetector.MouseClick:Connect(function()
        SetNextBotDifficulty(SharedMath.BOT_DIFFICULTY_EASY)
    end)
    MediumClickDetector.MouseClick:Connect(function()
        SetNextBotDifficulty(SharedMath.BOT_DIFFICULTY_MEDIUM)
    end)
    HardClickDetector.MouseClick:Connect(function()
        SetNextBotDifficulty(SharedMath.BOT_DIFFICULTY_HARD)
    end)

    UpdateDifficultyMarkerColors()
end

return SeatManager

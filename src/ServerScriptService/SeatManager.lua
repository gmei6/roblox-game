-- Path: src/ServerScriptService/SeatManager.lua
-- ClassName: ModuleScript

local SeatManager = {}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchManager = require(ServerScriptService:WaitForChild("MatchManager"))
local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ShowDifficultySelect = Remotes:WaitForChild("ShowDifficultySelect") :: RemoteEvent
local SelectBotDifficulty = Remotes:WaitForChild("SelectBotDifficulty") :: RemoteEvent

local WrestleTable = Workspace:WaitForChild("WrestleTable")
local SeatP2 = WrestleTable:WaitForChild("Seat_Player2") :: Seat
local PromptP2 = SeatP2:WaitForChild("ProximityPrompt") :: ProximityPrompt

local EasyMarker = WrestleTable:WaitForChild("EasyMarker") :: BasePart
local MediumMarker = WrestleTable:WaitForChild("MediumMarker") :: BasePart
local HardMarker = WrestleTable:WaitForChild("HardMarker") :: BasePart

-- Floor markers are leftover from the old pre-sit picker. Hide them so sitting
-- at the table is the only way to choose a bot.
for _, marker in { EasyMarker, MediumMarker, HardMarker } do
    marker.Transparency = 1
    marker.CanCollide = false
    marker.CanQuery = false
    local detector = marker:FindFirstChildOfClass("ClickDetector")
    if detector then
        detector.MaxActivationDistance = 0
    end
    local label = marker:FindFirstChild("Label")
    if label and label:IsA("LayerCollector") then
        label.Enabled = false
    end
end

SeatP2.CanTouch = false
SeatP2.Disabled = true
PromptP2.ObjectText = "Arm Wrestling"
PromptP2.ActionText = "Sit"
PromptP2.RequiresLineOfSight = false
PromptP2.MaxActivationDistance = 40
PromptP2.HoldDuration = 0
PromptP2.Enabled = true

local MatchActive = false
local WaitingForDifficulty: Player? = nil
local OccupantGraceUntil = 0
local matchConnections: { RBXScriptConnection } = {}

local VALID_DIFFICULTIES = {
    [SharedMath.BOT_DIFFICULTY_EASY] = true,
    [SharedMath.BOT_DIFFICULTY_MEDIUM] = true,
    [SharedMath.BOT_DIFFICULTY_HARD] = true,
}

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

local function HideDifficultySelect(player: Player?)
    if player then
        ShowDifficultySelect:FireClient(player, false)
    end
end

local function CleanupMatch(p1: Player?)
    MatchActive = false
    WaitingForDifficulty = nil
    DisconnectMatchListeners()
    HideDifficultySelect(p1)

    SetPlayerControlsLocked(p1, false)

    if p1 and p1.Character then
        local h1 = p1.Character:FindFirstChildOfClass("Humanoid")
        if h1 then
            h1.Sit = false
        end
    end

    SeatP2.Disabled = true
    task.wait(0.5)
    PromptP2.Enabled = true
end

local function AttachLifecycleGuards(p1: Player)
    local function onFault()
        if MatchActive or WaitingForDifficulty == p1 then
            if MatchActive then
                MatchManager.AbortMatch()
            end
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

    table.insert(
        matchConnections,
        SeatP2:GetPropertyChangedSignal("Occupant"):Connect(function()
            if SeatP2.Occupant == nil and os.clock() >= OccupantGraceUntil then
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
    if MatchActive or seat.Occupant ~= nil or WaitingForDifficulty ~= nil then
        return
    end
    local char = player.Character
    if not char then
        return
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 or hum.Sit then
        return
    end

    seat.Disabled = false
    seat:Sit(hum)
    if seat.Occupant ~= hum then
        local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
        if root then
            root.CFrame = seat.CFrame + Vector3.new(0, 2.5, 0)
        end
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
    WaitingForDifficulty = nil
    OccupantGraceUntil = os.clock() + 0.25
    PromptP2.Enabled = false
    HideDifficultySelect(p1)
    SetPlayerControlsLocked(p1, true)

    local tableTop = WrestleTable:FindFirstChild("TableTop") :: BasePart?
    local tablePos = tableTop and tableTop.Position or Vector3.new(0, 3.5, 0)

    task.spawn(function()
        MatchManager.RunMatch(p1, botDifficulty, tablePos)
        if MatchActive then
            CleanupMatch(p1)
        end
    end)
end

local function OfferDifficultySelect(player: Player)
    if MatchActive or WaitingForDifficulty ~= nil then
        return
    end

    WaitingForDifficulty = player
    OccupantGraceUntil = os.clock() + 0.25
    PromptP2.Enabled = false
    SetPlayerControlsLocked(player, true)
    AttachLifecycleGuards(player)
    ShowDifficultySelect:FireClient(player, true)
end

local function HandleSeat2OccupancyChanged()
    if MatchActive or WaitingForDifficulty ~= nil then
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

    OfferDifficultySelect(player)
end

function SeatManager.Init()
    PromptP2.Triggered:Connect(function(player)
        HandlePromptTrigger(SeatP2, player)
    end)
    SeatP2:GetPropertyChangedSignal("Occupant"):Connect(HandleSeat2OccupancyChanged)

    SelectBotDifficulty.OnServerEvent:Connect(function(player: Player, difficulty: any)
        if WaitingForDifficulty ~= player or MatchActive then
            return
        end
        if typeof(difficulty) ~= "string" or not VALID_DIFFICULTIES[difficulty] then
            return
        end
        TryStartBotMatch(player, difficulty)
    end)
end

return SeatManager

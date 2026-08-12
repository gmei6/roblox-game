-- Path: src/ServerScriptService/SeatManager.lua
-- ClassName: ModuleScript

local SeatManager = {}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchManager = require(ServerScriptService:WaitForChild("MatchManager"))

-- Debug-only: if only one real player is seated and the second seat stays empty for
-- this long, auto-start a bot match (Studio only -- see MatchManager's own Studio
-- guard on RunMatch's p2 = nil path, which this relies on as the real safety net).
local BOT_FILL_DELAY = 3.0
local BotFillScheduled = false

local WrestleTable = Workspace:WaitForChild("WrestleTable")
local SeatP1 = WrestleTable:WaitForChild("Seat_Player1") :: Seat
local SeatP2 = WrestleTable:WaitForChild("Seat_Player2") :: Seat
local PromptP1 = SeatP1:WaitForChild("ProximityPrompt") :: ProximityPrompt
local PromptP2 = SeatP2:WaitForChild("ProximityPrompt") :: ProximityPrompt

-- CanTouch=false alone does not suppress Roblox's built-in auto-sit-on-touch --
-- confirmed against Roblox's own Seat docs ("when a character touches an ENABLED
-- Seat...") and a devforum report that Seat:Sit() (used below, via the ProximityPrompt
-- flow) still works normally even while Disabled. Set once, permanently: this project
-- never wants touch-to-sit, only the scripted ProximityPrompt -> Seat:Sit() path.
SeatP1.CanTouch = false
SeatP2.CanTouch = false
SeatP1.Disabled = true
SeatP2.Disabled = true

local MatchActive = false
local matchConnections: { RBXScriptConnection } = {}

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

local function CleanupMatch(p1: Player?, p2: Player?)
    MatchActive = false
    DisconnectMatchListeners()

    SetPlayerControlsLocked(p1, false)
    SetPlayerControlsLocked(p2, false)

    if p1 and p1.Character then
        local h1 = p1.Character:FindFirstChildOfClass("Humanoid")
        if h1 then
            h1.Sit = false
        end
    end
    if p2 and p2.Character then
        local h2 = p2.Character:FindFirstChildOfClass("Humanoid")
        if h2 then
            h2.Sit = false
        end
    end

    task.wait(0.5)
    PromptP1.Enabled = true
    PromptP2.Enabled = true
end

local function AttachLifecycleGuards(p1: Player, p2: Player?)
    local function onFault()
        if MatchActive then
            MatchManager.AbortMatch()
            CleanupMatch(p1, p2)
        end
    end

    table.insert(
        matchConnections,
        Players.PlayerRemoving:Connect(function(player)
            if player == p1 or player == p2 then
                onFault()
            end
        end)
    )

    -- Catch un-sitting faults mid-match
    table.insert(
        matchConnections,
        SeatP1:GetPropertyChangedSignal("Occupant"):Connect(function()
            if MatchActive and SeatP1.Occupant == nil then
                onFault()
            end
        end)
    )
    table.insert(
        matchConnections,
        SeatP2:GetPropertyChangedSignal("Occupant"):Connect(function()
            if MatchActive and SeatP2.Occupant == nil then
                onFault()
            end
        end)
    )

    for _, player in ipairs({ p1, p2 }) do
        if player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                table.insert(matchConnections, hum.Died:Connect(onFault))
            end
            table.insert(
                matchConnections,
                player.Character.AncestryChanged:Connect(function(_, parent)
                    if not parent then
                        onFault()
                    end
                end)
            )
        end
        table.insert(matchConnections, player.CharacterRemoving:Connect(onFault))
    end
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

-- Debug-only: starts a match with p1 alone against MatchManager's scripted bot.
-- Re-validates every condition fresh (nothing assumed from when the delay was
-- scheduled) since 3 seconds is enough time for a real second player to have sat
-- down, or for the match to have started/ended through some other path already.
local function TryStartBotMatch(p1: Player)
    if not RunService:IsStudio() then
        return
    end
    if MatchActive then
        return
    end
    if SeatP2.Occupant ~= nil then
        return
    end
    local hum1 = SeatP1.Occupant
    if not hum1 or Players:GetPlayerFromCharacter(hum1.Parent) ~= p1 then
        return
    end

    MatchActive = true

    PromptP1.Enabled = false
    PromptP2.Enabled = false

    SetPlayerControlsLocked(p1, true)
    AttachLifecycleGuards(p1, nil)

    local tableTop = WrestleTable:FindFirstChild("TableTop") :: BasePart?
    local tablePos = tableTop and tableTop.Position or Vector3.new(0, 3.5, 0)

    task.spawn(function()
        MatchManager.RunMatch(p1, nil, tablePos)
        if MatchActive then
            CleanupMatch(p1, nil)
        end
    end)
end

local function CheckSeatOccupancy()
    if MatchActive then
        return
    end
    local hum1 = SeatP1.Occupant
    local hum2 = SeatP2.Occupant
    if hum1 and hum2 then
        local p1 = Players:GetPlayerFromCharacter(hum1.Parent)
        local p2 = Players:GetPlayerFromCharacter(hum2.Parent)
        if p1 and p2 and p1 ~= p2 and p1.Parent == Players and p2.Parent == Players then
            MatchActive = true

            PromptP1.Enabled = false
            PromptP2.Enabled = false

            SetPlayerControlsLocked(p1, true)
            SetPlayerControlsLocked(p2, true)
            AttachLifecycleGuards(p1, p2)

            local tableTop = WrestleTable:FindFirstChild("TableTop") :: BasePart?
            local tablePos = tableTop and tableTop.Position or Vector3.new(0, 3.5, 0)

            task.spawn(function()
                MatchManager.RunMatch(p1, p2, tablePos)
                if MatchActive then
                    CleanupMatch(p1, p2)
                end
            end)
        end
        return
    end

    if RunService:IsStudio() and hum1 and not hum2 and not BotFillScheduled then
        local p1 = Players:GetPlayerFromCharacter(hum1.Parent)
        if p1 then
            BotFillScheduled = true
            task.delay(BOT_FILL_DELAY, function()
                BotFillScheduled = false
                TryStartBotMatch(p1)
            end)
        end
    elseif not hum1 then
        BotFillScheduled = false
    end
end

function SeatManager.Init()
    PromptP1.Triggered:Connect(function(player)
        HandlePromptTrigger(SeatP1, player)
    end)
    PromptP2.Triggered:Connect(function(player)
        HandlePromptTrigger(SeatP2, player)
    end)
    SeatP1:GetPropertyChangedSignal("Occupant"):Connect(CheckSeatOccupancy)
    SeatP2:GetPropertyChangedSignal("Occupant"):Connect(CheckSeatOccupancy)
end

return SeatManager

-- Path: src/StarterGui/ArmWrestleGui/DialController.client.lua
-- ClassName: LocalScript

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))
local WrestleVisuals = require(ReplicatedStorage:WaitForChild("WrestleVisuals"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local SubmitClick = Remotes:WaitForChild("SubmitClick") :: RemoteEvent
local SyncMatchStart = Remotes:WaitForChild("SyncMatchStart") :: RemoteEvent
local SyncMomentum = Remotes:WaitForChild("SyncMomentum") :: RemoteEvent
local SyncMatchEnd = Remotes:WaitForChild("SyncMatchEnd") :: RemoteEvent

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local Gui = script.Parent :: ScreenGui
local DialFrame = Gui:WaitForChild("DialFrame") :: Frame
local ZoneGood = DialFrame:WaitForChild("ZoneGood") :: Frame
local ZonePerfect = DialFrame:WaitForChild("ZonePerfect") :: Frame
local NeedleHolder = DialFrame:WaitForChild("NeedleHolder") :: Frame
local Needle = NeedleHolder:WaitForChild("Needle") :: Frame
local CountdownLabel = DialFrame:WaitForChild("CountdownLabel") :: TextLabel
local MomentumBarContainer = Gui:WaitForChild("MomentumBarContainer") :: Frame
local MomentumBarFill = MomentumBarContainer:WaitForChild("MomentumBarFill") :: Frame
local EndMatchBanner = Gui:WaitForChild("EndMatchBanner") :: TextLabel

local MatchActive = false
local StartTime = 0
local MasterSeed = 0
local ActiveRenderRotationId = 0
local HasClickedThisRotation = false
local LocalPlayerRole = 0

local ACTION_BLOCK_JUMP = "ArmWrestleBlockJump"

local function UpdateZoneVisuals(rotationId: number)
    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, rotationId)
    ZoneGood.Rotation = targetAngle
    ZonePerfect.Rotation = targetAngle
end

RunService.RenderStepped:Connect(function()
    if not MatchActive or StartTime == 0 then
        return
    end
    local now = Workspace:GetServerTimeNow()

    if now < StartTime then
        NeedleHolder.Rotation = 0
        CountdownLabel.Text = tostring(math.max(1, math.ceil(StartTime - now)))
        return
    else
        if CountdownLabel.Text ~= "" and CountdownLabel.Text ~= "GO!" then
            CountdownLabel.Text = "GO!"
            task.delay(0.5, function()
                if MatchActive then
                    CountdownLabel.Text = ""
                end
            end)
        end
    end

    local currentRotationId = math.max(1, math.floor((now - StartTime) / SharedMath.ROTATION_DURATION) + 1)

    if currentRotationId ~= ActiveRenderRotationId then
        ActiveRenderRotationId = currentRotationId
        HasClickedThisRotation = false
        Needle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        UpdateZoneVisuals(currentRotationId)
    end

    NeedleHolder.Rotation = SharedMath.GetNeedleAngle(now, StartTime)
end)

local function ProcessClickInput()
    if not MatchActive or HasClickedThisRotation or not DialFrame.Visible then
        return
    end

    local now = Workspace:GetServerTimeNow()
    if now < StartTime then
        return
    end

    HasClickedThisRotation = true

    local clickRotId = math.floor((now - StartTime) / SharedMath.ROTATION_DURATION) + 1
    local currentNeedle = SharedMath.GetNeedleAngle(now, StartTime)
    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, clickRotId)
    local angularDist = SharedMath.GetShortestAngularDistance(currentNeedle, targetAngle)

    local clickSound = SoundService:FindFirstChild("ClickSound") :: Sound?

    if angularDist <= (SharedMath.ZONE_WIDTH_PERFECT / 2) then
        Needle.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    elseif angularDist <= (SharedMath.ZONE_WIDTH_GOOD / 2) then
        Needle.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    else
        Needle.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    end

    SubmitClick:FireServer(clickRotId)
end

local function HandleJumpInput(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        ProcessClickInput()
    end
    -- Unconditionally sink all input states (Begin/End/Cancel) so Spacebar release does not trigger engine jump/unseat
    return Enum.ContextActionResult.Sink
end

local function OnInputBegan(input: InputObject, processed: boolean)
    if processed or not MatchActive then
        return
    end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        ProcessClickInput()
    end
end

UserInputService.InputBegan:Connect(OnInputBegan)

SyncMatchStart.OnClientEvent:Connect(
    function(startTime: number, seed: number, p1Id: number, p2Id: number, isBotMatch: boolean, tablePosition: Vector3)
        StartTime = startTime
        MasterSeed = seed
        ActiveRenderRotationId = 0
        HasClickedThisRotation = false
        MatchActive = true

        -- p2Id is inert placeholder data when isBotMatch is true (see MatchManager's
        -- BOT_USER_ID comment) -- never compare against it in that case. A bystander
        -- player's real UserId (e.g. a Studio local-server test client) could
        -- otherwise coincidentally match the bot's placeholder ID and hijack their
        -- screen with this match's UI.
        if LocalPlayer.UserId == p1Id then
            LocalPlayerRole = 1
        elseif not isBotMatch and LocalPlayer.UserId == p2Id then
            LocalPlayerRole = 2
        else
            LocalPlayerRole = 0
        end

        local wrestleTable = Workspace:FindFirstChild("WrestleTable")
        if wrestleTable then
            local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
            WrestleVisuals.ResetTilt(armJoint)
        end

        if LocalPlayerRole > 0 then
            DialFrame.Visible = true
            MomentumBarContainer.Visible = true
            MomentumBarFill.Size = UDim2.fromScale(0.5, 1)
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
            EndMatchBanner.Visible = false
            CountdownLabel.Text = ""

            Camera.CameraType = Enum.CameraType.Scriptable
            Camera.CFrame = CFrame.lookAt(tablePosition + Vector3.new(0, 4, 6), tablePosition)

            ContextActionService:BindActionAtPriority(
                ACTION_BLOCK_JUMP,
                HandleJumpInput,
                false,
                Enum.ContextActionPriority.High.Value,
                Enum.KeyCode.Space,
                Enum.KeyCode.ButtonA
            )
        end
    end
)

SyncMomentum.OnClientEvent:Connect(function(newMomentum: number)
    local wrestleTable = Workspace:FindFirstChild("WrestleTable")
    if wrestleTable then
        local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
        WrestleVisuals.ApplyMomentumTilt(armJoint, newMomentum)
    end

    if MomentumBarFill then
        local fillRatio = 0.5 + (newMomentum / (SharedMath.MAX_MOMENTUM * 2))
        MomentumBarFill.Size = UDim2.fromScale(math.clamp(fillRatio, 0, 1), 1)

        local myAdvantage = 0
        if LocalPlayerRole == 1 then
            myAdvantage = newMomentum
        elseif LocalPlayerRole == 2 then
            myAdvantage = -newMomentum
        end

        if myAdvantage > 0 then
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
        elseif myAdvantage < 0 then
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
        else
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        end
    end
end)

SyncMatchEnd.OnClientEvent:Connect(function(winnerId: number, isBotWinner: boolean)
    MatchActive = false
    DialFrame.Visible = false
    MomentumBarContainer.Visible = false

    -- SyncMatchEnd:FireAllClients fires for every connected player, not just the two
    -- who sat at this table -- gate the banner the same way SyncMatchStart gates the
    -- dial, or every player on the server sees every match's result banner.
    if LocalPlayerRole > 0 then
        -- isBotWinner is checked BEFORE any winnerId comparison, and independently of
        -- it -- winnerId is never a bot sentinel (see MatchManager's SyncMatchEnd
        -- comment), so this can never misfire against a real player's UserId no matter
        -- what value it happens to hold (e.g. a Studio local-server test client's
        -- negative UserId).
        if isBotWinner then
            EndMatchBanner.Text = "DEFEAT!"
            EndMatchBanner.TextColor3 = Color3.fromRGB(231, 76, 60)
        elseif winnerId ~= 0 then
            if winnerId == LocalPlayer.UserId then
                EndMatchBanner.Text = "VICTORY!"
                EndMatchBanner.TextColor3 = Color3.fromRGB(80, 200, 120)
            else
                EndMatchBanner.Text = "DEFEAT!"
                EndMatchBanner.TextColor3 = Color3.fromRGB(231, 76, 60)
            end
        else
            EndMatchBanner.Text = "DRAW!"
            EndMatchBanner.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
        EndMatchBanner.Visible = true
        LocalPlayerRole = 0
    end

    ContextActionService:UnbindAction(ACTION_BLOCK_JUMP)

    local wrestleTable = Workspace:FindFirstChild("WrestleTable")
    if wrestleTable then
        local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
        WrestleVisuals.ResetTilt(armJoint)
    end

    Camera.CameraType = Enum.CameraType.Custom
    if LocalPlayer.Character then
        local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            Camera.CameraSubject = humanoid
        end
    end

    task.delay(2.0, function()
        EndMatchBanner.Visible = false
    end)
end)

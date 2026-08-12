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
local ChalkShapes = require(ReplicatedStorage:WaitForChild("ChalkShapes"))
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
local ZoneMiss = DialFrame:WaitForChild("ZoneMiss") :: Frame
local ZoneTrack = DialFrame:WaitForChild("ZoneTrack") :: ImageLabel
local NeedleHolder = DialFrame:WaitForChild("NeedleHolder") :: Frame
local Needle = NeedleHolder:WaitForChild("Needle") :: Frame
local HexagonCountdown = DialFrame:WaitForChild("HexagonCountdown") :: ImageLabel
local CountdownLabel = HexagonCountdown:WaitForChild("CountdownLabel") :: TextLabel
local MomentumBarContainer = Gui:WaitForChild("MomentumBarContainer") :: Frame
local MomentumBarFill = MomentumBarContainer:WaitForChild("MomentumBarFill") :: Frame
local TopBanner = Gui:WaitForChild("TopBanner") :: Frame
local BottomBanner = Gui:WaitForChild("BottomBanner") :: Frame
local EndMatchBanner = Gui:WaitForChild("EndMatchBanner") :: TextLabel

local MatchActive = false
local StartTime = 0
local MasterSeed = 0
local ActiveRenderRotationId = 0
local HasClickedThisRotation = false
local LocalPlayerRole = 0

local LastClickScore = SharedMath.SCORE_SKIP
local CurrentMomentum = 0

local ACTION_BLOCK_JUMP = "ArmWrestleBlockJump"

-- Palette transcribed from the approved mockup's `:root` custom properties
-- (`.lavish/ui-concept.html`). Nothing in this UI should use an off-palette colour.
local CHALK_WHITE = Color3.fromRGB(211, 211, 211)
local BURNT_ORANGE = Color3.fromRGB(179, 71, 0)
local CRIMSON = Color3.fromRGB(139, 0, 0)
local GREY_LINE = Color3.fromRGB(140, 140, 140)
local BG_DARK = Color3.fromRGB(10, 10, 10)
local TRACK_GREY = Color3.fromRGB(60, 60, 60)

-- Dial geometry, in the mockup's own units. Its `.dial-container` is 320px and its arcs
-- are `<circle r="45" stroke-width="10">` in a 100-unit viewBox, i.e. radius 144px and
-- band thickness 32px once scaled up.
local DIAL_RESOLUTION = 320
local ARC_RADIUS = 144
local ARC_THICKNESS = 32
-- Halos are drawn on an oversized canvas matching the Halo ImageLabel's 40px overhang,
-- so the soft outer falloff is not clipped at the dial's bounding box.
local HALO_RESOLUTION = 360
local HALO_THICKNESS = 40
local HALO_SOFTNESS = 10
local HALO_SWEEP_BLEED = 6
local HALO_DURATION = 0.5
-- The miss band is decorative "you are approaching the zone" shading, exactly as the
-- mockup's long red arc is. It is NOT a scoring boundary: a miss is anything outside
-- ZONE_WIDTH_GOOD, which is what the server independently reconstructs.
local MISS_SWEEP_DEGREES = 150
local COUNTDOWN_HOLD = 0.5

local ZONE_TIERS = {
    {
        Frame = ZoneMiss,
        Sweep = MISS_SWEEP_DEGREES,
        Color = CRIMSON,
        HaloColor = Color3.fromRGB(255, 50, 50),
        Seed = 11,
    },
    {
        Frame = ZoneGood,
        Sweep = SharedMath.ZONE_WIDTH_GOOD,
        Color = BURNT_ORANGE,
        HaloColor = Color3.fromRGB(255, 120, 0),
        Seed = 23,
    },
    {
        Frame = ZonePerfect,
        Sweep = SharedMath.ZONE_WIDTH_PERFECT,
        Color = CHALK_WHITE,
        HaloColor = Color3.fromRGB(255, 255, 255),
        Seed = 37,
    },
}

local FistContent = nil
local HaloTokens: { [Instance]: number } = {}
local CountdownToken = 0

-- Draws every shape the mockup needs that a Frame cannot be. Each shape degrades to the
-- plain-Frame approximation baked into default.project.json if this client cannot create
-- EditableImages, so the dial is never left invisible.
local function BuildChalkArtwork()
    local trackContent = ChalkShapes.CreateRingArc({
        Resolution = DIAL_RESOLUTION,
        Radius = ARC_RADIUS,
        Thickness = ARC_THICKNESS,
        Color = TRACK_GREY,
        Alpha = 0.4,
        Grain = 0.1,
        GrainSeed = 5,
    })
    if trackContent ~= nil then
        ZoneTrack.ImageContent = trackContent
    end

    for _, tier in ZONE_TIERS do
        local arc = tier.Frame:WaitForChild("Arc") :: ImageLabel
        local halo = tier.Frame:WaitForChild("Halo") :: ImageLabel
        local fallback = tier.Frame:WaitForChild("SpokeFallback") :: Frame

        local arcContent = ChalkShapes.CreateRingArc({
            Resolution = DIAL_RESOLUTION,
            Radius = ARC_RADIUS,
            Thickness = ARC_THICKNESS,
            SweepDegrees = tier.Sweep,
            Color = tier.Color,
            Grain = 0.15,
            GrainSeed = tier.Seed,
        })
        if arcContent == nil then
            fallback.Visible = true
            continue
        end
        arc.ImageContent = arcContent

        local haloContent = ChalkShapes.CreateRingArc({
            Resolution = HALO_RESOLUTION,
            Radius = ARC_RADIUS,
            Thickness = HALO_THICKNESS,
            SweepDegrees = tier.Sweep + HALO_SWEEP_BLEED,
            Softness = HALO_SOFTNESS,
            Color = tier.HaloColor,
            Alpha = 0.7,
        })
        if haloContent ~= nil then
            halo.ImageContent = haloContent
        end
    end

    local hexagonContent = ChalkShapes.CreateHexagonBadge({
        -- Twice the badge's 120x138 display size, so the hexagon's diagonals stay crisp.
        Width = 240,
        Height = 276,
        BorderThickness = 8,
        BorderColor = GREY_LINE,
        BorderAlpha = 0.7,
        FillColor = BG_DARK,
        FillAlpha = 1,
        Grain = 0.08,
        GrainSeed = 53,
    })
    if hexagonContent ~= nil then
        HexagonCountdown.ImageContent = hexagonContent
    else
        -- Degrade to the rounded-rectangle badge already described in default.project.json.
        HexagonCountdown.BackgroundTransparency = 0
        local stroke = HexagonCountdown:FindFirstChildOfClass("UIStroke")
        if stroke then
            stroke.Enabled = true
        end
    end

    FistContent = ChalkShapes.CreateFist({ Resolution = 96 })
end

BuildChalkArtwork()

local function ScoreColour(score: number): Color3
    if score == SharedMath.SCORE_PERFECT then
        return CHALK_WHITE
    elseif score == SharedMath.SCORE_GOOD then
        return BURNT_ORANGE
    end
    return CRIMSON
end

local function UpdateZoneVisuals(rotationId: number)
    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, rotationId)
    ZoneMiss.Rotation = targetAngle
    ZoneGood.Rotation = targetAngle
    ZonePerfect.Rotation = targetAngle
end

-- The mockup's round history reads as a row of fists tinted per score tier. A Roblox
-- TextLabel cannot do that with an emoji glyph -- the colour-font fallback that renders
-- an emoji ignores TextColor3, so every fist came out the same default colour and the
-- history carried no information. The icon is therefore an ImageLabel over the mockup's
-- own SVG silhouette, tinted with ImageColor3.
local function AppendFist(bannerFrame: Frame, score: number)
    local order = 0
    for _, child in bannerFrame:GetChildren() do
        if child:IsA("GuiObject") then
            order += 1
        end
    end

    local fist: GuiObject
    if FistContent ~= nil then
        local icon = Instance.new("ImageLabel")
        icon.BackgroundTransparency = 1
        icon.ImageContent = FistContent
        icon.ImageColor3 = ScoreColour(score)
        fist = icon
    else
        -- No EditableImage on this client: a flat colour chip still carries the whole
        -- point of the row, which is reading the round history by colour.
        local chip = Instance.new("Frame")
        chip.BorderSizePixel = 0
        chip.BackgroundColor3 = ScoreColour(score)
        fist = chip
    end
    fist.Name = "Fist"
    fist.Size = UDim2.fromOffset(24, 24)
    fist.LayoutOrder = order
    fist.Parent = bannerFrame
end

local function TriggerHaloGlow(zoneFrame: Frame)
    local halo = zoneFrame:FindFirstChild("Halo") :: GuiObject?
    if halo == nil then
        return
    end
    -- Token guard so a stale hide timer cannot black out a halo a newer click just lit.
    local token = (HaloTokens[zoneFrame] or 0) + 1
    HaloTokens[zoneFrame] = token
    halo.Visible = true
    task.delay(HALO_DURATION, function()
        if HaloTokens[zoneFrame] == token then
            halo.Visible = false
        end
    end)
end

RunService.RenderStepped:Connect(function()
    if not MatchActive or StartTime == 0 then
        return
    end
    local now = Workspace:GetServerTimeNow()

    if now < StartTime then
        NeedleHolder.Rotation = 0
        HexagonCountdown.Visible = true
        CountdownLabel.Text = tostring(math.max(1, math.ceil(StartTime - now)))
        return
    elseif HexagonCountdown.Visible and CountdownLabel.Text ~= "GO!" then
        -- Keyed off Visible rather than the label text, so a client that joins the match
        -- after StartTime has already passed still gets the badge dismissed.
        CountdownLabel.Text = "GO!"
        CountdownToken += 1
        local token = CountdownToken
        task.delay(COUNTDOWN_HOLD, function()
            if CountdownToken == token then
                CountdownLabel.Text = ""
                HexagonCountdown.Visible = false
            end
        end)
    end

    local currentRotationId = math.max(1, math.floor((now - StartTime) / SharedMath.ROTATION_DURATION) + 1)

    if currentRotationId ~= ActiveRenderRotationId then
        ActiveRenderRotationId = currentRotationId
        HasClickedThisRotation = false
        Needle.BackgroundColor3 = CHALK_WHITE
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
        Needle.BackgroundColor3 = CHALK_WHITE
        LastClickScore = SharedMath.SCORE_PERFECT
        TriggerHaloGlow(ZonePerfect)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    elseif angularDist <= (SharedMath.ZONE_WIDTH_GOOD / 2) then
        Needle.BackgroundColor3 = BURNT_ORANGE
        LastClickScore = SharedMath.SCORE_GOOD
        TriggerHaloGlow(ZoneGood)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    else
        Needle.BackgroundColor3 = CRIMSON
        LastClickScore = SharedMath.SCORE_MISS
        TriggerHaloGlow(ZoneMiss)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    end

    AppendFist(TopBanner, LastClickScore)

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
        LastClickScore = SharedMath.SCORE_SKIP
        CurrentMomentum = 0

        -- GuiObject, not Frame/TextLabel: the fists are ImageLabels now, and this must
        -- keep skipping the UIListLayout/UIPadding that lay the banner out.
        for _, child in TopBanner:GetChildren() do
            if child:IsA("GuiObject") then
                child:Destroy()
            end
        end
        for _, child in BottomBanner:GetChildren() do
            if child:IsA("GuiObject") then
                child:Destroy()
            end
        end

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
            TopBanner.Visible = true
            BottomBanner.Visible = true
            MomentumBarFill.Size = UDim2.fromScale(0.5, 1)
            MomentumBarFill.BackgroundColor3 = GREY_LINE
            EndMatchBanner.Visible = false
            -- Invalidate any pending dismiss timer from the previous match's "GO!".
            CountdownToken += 1
            HexagonCountdown.Visible = true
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
            MomentumBarFill.BackgroundColor3 = CHALK_WHITE
        elseif myAdvantage < 0 then
            MomentumBarFill.BackgroundColor3 = CRIMSON
        else
            MomentumBarFill.BackgroundColor3 = GREY_LINE
        end
    end

    if MatchActive and LocalPlayerRole > 0 then
        local deltaM = newMomentum - CurrentMomentum
        local myScore = LastClickScore

        -- If player didn't click this rotation, evaluate their score as SKIP
        if not HasClickedThisRotation then
            myScore = SharedMath.SCORE_SKIP
            AppendFist(TopBanner, myScore)
        end

        -- p2Score = p1Score - deltaM
        local opponentScore = myScore - deltaM
        if LocalPlayerRole == 2 then
            opponentScore = myScore + deltaM
        end

        AppendFist(BottomBanner, opponentScore)

        -- Reset LastClickScore for the next turn
        LastClickScore = SharedMath.SCORE_SKIP
    end
    CurrentMomentum = newMomentum
end)

SyncMatchEnd.OnClientEvent:Connect(function(winnerId: number, isBotWinner: boolean)
    MatchActive = false
    DialFrame.Visible = false
    MomentumBarContainer.Visible = false
    TopBanner.Visible = false
    BottomBanner.Visible = false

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
            EndMatchBanner.TextColor3 = CRIMSON
        elseif winnerId ~= 0 then
            if winnerId == LocalPlayer.UserId then
                EndMatchBanner.Text = "VICTORY!"
                EndMatchBanner.TextColor3 = CHALK_WHITE
            else
                EndMatchBanner.Text = "DEFEAT!"
                EndMatchBanner.TextColor3 = CRIMSON
            end
        else
            EndMatchBanner.Text = "DRAW!"
            EndMatchBanner.TextColor3 = GREY_LINE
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

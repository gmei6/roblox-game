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
local LocalStreak = 0
local LocalBotStreak = 0
local FrozenP1Streak = 0
local FrozenP2Streak = 0
local RotationStartTime = 0
local RotationDuration = SharedMath.ROTATION_DURATION
local WinMargin = SharedMath.WIN_MARGIN_MEDIUM

local ACTION_BLOCK_JUMP = "ArmWrestleBlockJump"

-- Palette transcribed from the approved mockup's `:root` custom properties
-- (`.lavish/ui-concept.html`). Nothing in this UI should use an off-palette colour.
local CHALK_WHITE = Color3.fromRGB(211, 211, 211)
local BURNT_ORANGE = Color3.fromRGB(179, 71, 0)
local CRIMSON = Color3.fromRGB(139, 0, 0)
local GREY_LINE = Color3.fromRGB(140, 140, 140)
local BG_DARK = Color3.fromRGB(10, 10, 10)
local TRACK_GREY = Color3.fromRGB(60, 60, 60)

-- Dial geometry. Raster canvas stays 320 so EditableImage cost is unchanged; the
-- on-screen DialFrame is larger, and the band sits closer to the rim so the needle
-- travels more pixels before it hits a zone.
local DIAL_RESOLUTION = 320
local ARC_RADIUS = 150
local ARC_THICKNESS = 20
local DIAL_IDLE_SIZE = 400
local DIAL_MATCH_SIZE = 560
-- Halo canvas is a uniform scale of the dial canvas so the glow stays on the
-- same radius as the coloured band at any DialFrame size.
local HALO_RESOLUTION = 360
local HALO_SCALE = HALO_RESOLUTION / DIAL_RESOLUTION
local HALO_THICKNESS = ARC_THICKNESS * HALO_SCALE + 12
local HALO_SOFTNESS = 8
local HALO_SWEEP_BLEED = 6
local HALO_RADIUS = ARC_RADIUS * HALO_SCALE
local HALO_DURATION = 0.55
local HIT_FLASH_DURATION = 0.45
local COUNTDOWN_HOLD = 0.5
local HitFlashTokens: { [Instance]: number } = {}
local HitCallout: TextLabel? = nil

local ZONE_TIERS = {
    {
        Frame = ZoneGood,
        Sweep = SharedMath.ZONE_WIDTH_ORANGE,
        Color = BURNT_ORANGE,
        HaloColor = Color3.fromRGB(255, 120, 0),
        Seed = 23,
    },
    {
        Frame = ZoneMiss,
        Sweep = SharedMath.ZONE_WIDTH_RED,
        Color = CRIMSON,
        HaloColor = Color3.fromRGB(255, 32, 32),
        Seed = 11,
    },
    {
        Frame = ZonePerfect,
        Sweep = SharedMath.ZONE_WIDTH_WHITE,
        Color = CHALK_WHITE,
        HaloColor = Color3.fromRGB(255, 255, 255),
        Seed = 37,
    },
}

local FistContent = nil
local RingHalo: ImageLabel? = nil
local HaloTokens: { [Instance]: number } = {}
local CountdownToken = 0
local InputByRotation: { [number]: number } = {}
local NextHistoryRotation = 1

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

        halo.Size = UDim2.fromScale(HALO_SCALE, HALO_SCALE)
        local haloContent = ChalkShapes.CreateRingArc({
            Resolution = HALO_RESOLUTION,
            Radius = HALO_RADIUS,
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

    if RingHalo == nil then
        local existing = DialFrame:FindFirstChild("RingHalo")
        if existing and existing:IsA("ImageLabel") then
            RingHalo = existing
        else
            local halo = Instance.new("ImageLabel")
            halo.Name = "RingHalo"
            halo.AnchorPoint = Vector2.new(0.5, 0.5)
            halo.Position = UDim2.fromScale(0.5, 0.5)
            halo.BackgroundTransparency = 1
            halo.Visible = false
            halo.ZIndex = 5
            halo.Parent = DialFrame
            RingHalo = halo
        end
    end
    if RingHalo then
        RingHalo.Size = UDim2.fromScale(HALO_SCALE, HALO_SCALE)
        local missHalo = ChalkShapes.CreateRingArc({
            Resolution = HALO_RESOLUTION,
            Radius = HALO_RADIUS,
            Thickness = HALO_THICKNESS,
            Color = GREY_LINE,
            Alpha = 0.7,
            Softness = HALO_SOFTNESS,
        })
        if missHalo ~= nil then
            RingHalo.ImageContent = missHalo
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

local function EnsureNeedleTip()
    if Needle:FindFirstChild("Tip") then
        return
    end
    local tip = Instance.new("Frame")
    tip.Name = "Tip"
    tip.AnchorPoint = Vector2.new(0.5, 0.5)
    local fromRimScale = 1 - (ARC_RADIUS / (DIAL_RESOLUTION / 2))
    tip.Position = UDim2.fromScale(0.5, fromRimScale)
    tip.Size = UDim2.fromOffset(10, 10)
    tip.BackgroundColor3 = CHALK_WHITE
    tip.BorderSizePixel = 0
    tip.ZIndex = 31
    tip.Parent = Needle
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = tip
end

EnsureNeedleTip()

local function ApplyStreakZoneWidths(p1Streak: number, p2Streak: number?)
    local widths = SharedMath.GetZoneWidthsForStreak(p1Streak, p2Streak)
    ZONE_TIERS[1].Sweep = widths.orange
    ZONE_TIERS[2].Sweep = widths.red
    ZONE_TIERS[3].Sweep = widths.white
    ZoneGood.Visible = widths.orange > 0.5
    ZoneMiss.Visible = widths.red > 0.5
    ZonePerfect.Visible = widths.white > 0.5
    BuildChalkArtwork()
end

local YouLabel: TextLabel? = nil
local BotLabel: TextLabel? = nil
local AdvantageStatus: TextLabel? = nil

local function EnsureAdvantageHud()
    if YouLabel and BotLabel and AdvantageStatus then
        return
    end

    local function makeLabel(name: string, position: UDim2, anchor: Vector2): TextLabel
        local existing = MomentumBarContainer:FindFirstChild(name)
        if existing and existing:IsA("TextLabel") then
            return existing
        end
        local label = Instance.new("TextLabel")
        label.Name = name
        label.Size = UDim2.fromOffset(80, 22)
        label.AnchorPoint = anchor
        label.Position = position
        label.BackgroundTransparency = 1
        label.Font = Enum.Font.GothamBold
        label.TextScaled = true
        label.TextColor3 = CHALK_WHITE
        label.Parent = MomentumBarContainer
        return label
    end

    YouLabel = makeLabel("YouLabel", UDim2.new(1, 0, 0, -4), Vector2.new(1, 1))
    YouLabel.Text = "YOU"
    YouLabel.ZIndex = 32
    BotLabel = makeLabel("BotLabel", UDim2.fromOffset(0, -4), Vector2.new(0, 1))
    BotLabel.Text = "BOT"
    BotLabel.ZIndex = 32
    AdvantageStatus = makeLabel("AdvantageStatus", UDim2.new(0.5, 0, 1, 8), Vector2.new(0.5, 0))
    AdvantageStatus.Size = UDim2.fromOffset(360, 28)
    AdvantageStatus.Text = "EVEN  0"
    AdvantageStatus.TextColor3 = GREY_LINE
    AdvantageStatus.ZIndex = 32

    if not MomentumBarContainer:FindFirstChild("CenterNotch") then
        local notch = Instance.new("Frame")
        notch.Name = "CenterNotch"
        notch.AnchorPoint = Vector2.new(0.5, 0.5)
        notch.Position = UDim2.fromScale(0.5, 0.5)
        notch.Size = UDim2.fromOffset(3, 36)
        notch.BackgroundColor3 = CHALK_WHITE
        notch.BorderSizePixel = 0
        notch.ZIndex = 33
        notch.Parent = MomentumBarContainer
    end
    MomentumBarFill.ZIndex = 31
    MomentumBarContainer.ZIndex = 30
end

local function UpdateAdvantageStatus(myAdvantage: number)
    EnsureAdvantageHud()
    if not AdvantageStatus or not YouLabel or not BotLabel then
        return
    end
    local goal = "  FIRST TO " .. tostring(WinMargin)
    local magnitude = math.floor(math.abs(myAdvantage) + 0.5)
    if myAdvantage > 0 then
        AdvantageStatus.Text = "YOU  +" .. tostring(magnitude) .. goal
        AdvantageStatus.TextColor3 = CHALK_WHITE
        YouLabel.TextColor3 = CHALK_WHITE
        BotLabel.TextColor3 = GREY_LINE
    elseif myAdvantage < 0 then
        AdvantageStatus.Text = "BOT  +" .. tostring(magnitude) .. goal
        AdvantageStatus.TextColor3 = CRIMSON
        YouLabel.TextColor3 = GREY_LINE
        BotLabel.TextColor3 = CRIMSON
    else
        AdvantageStatus.Text = "EVEN  0" .. goal
        AdvantageStatus.TextColor3 = GREY_LINE
        YouLabel.TextColor3 = CHALK_WHITE
        BotLabel.TextColor3 = CHALK_WHITE
    end
end

local function SetHowToHintVisible(visible: boolean)
    local hintGui = LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("HowToHint")
    if hintGui and hintGui:IsA("ScreenGui") then
        hintGui.Enabled = visible
    end
end

local function EnterTable2DView(tablePosition: Vector3)
    local veil = Gui:FindFirstChild("MatchVeil")
    if not veil then
        veil = Instance.new("Frame")
        veil.Name = "MatchVeil"
        veil.Size = UDim2.fromScale(1, 1)
        veil.BackgroundColor3 = Color3.fromRGB(6, 6, 6)
        veil.BackgroundTransparency = 0.25
        veil.BorderSizePixel = 0
        veil.ZIndex = 0
        veil.Parent = Gui
    end
    veil.Visible = true
    DialFrame.Size = UDim2.fromOffset(DIAL_MATCH_SIZE, DIAL_MATCH_SIZE)
    Camera.CameraType = Enum.CameraType.Scriptable
    Camera.CFrame = CFrame.lookAt(tablePosition + Vector3.new(8, 4, 0), tablePosition)
end

local function ExitTable2DView()
    local veil = Gui:FindFirstChild("MatchVeil")
    if veil and veil:IsA("GuiObject") then
        veil.Visible = false
    end
    DialFrame.Size = UDim2.fromOffset(DIAL_IDLE_SIZE, DIAL_IDLE_SIZE)
    Camera.CameraType = Enum.CameraType.Custom
    if LocalPlayer.Character then
        local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            Camera.CameraSubject = humanoid
        end
    end
end

local function ScoreColour(score: number): Color3
    if score == SharedMath.SCORE_PERFECT then
        return CHALK_WHITE
    elseif score == SharedMath.SCORE_GREAT then
        return CRIMSON
    elseif score == SharedMath.SCORE_GOOD then
        return BURNT_ORANGE
    end
    return GREY_LINE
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

local function EnsureHitCallout(): TextLabel
    if HitCallout then
        return HitCallout
    end
    local label = Instance.new("TextLabel")
    label.Name = "HitCallout"
    label.AnchorPoint = Vector2.new(0.5, 0.5)
    label.Position = UDim2.fromScale(0.5, 0.5)
    label.Size = UDim2.fromOffset(200, 56)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.TextScaled = true
    label.Visible = false
    label.ZIndex = 25
    label.Parent = DialFrame
    HitCallout = label
    return label
end

local function FlashHitZone(zoneFrame: Frame, score: number)
    local halo = zoneFrame:FindFirstChild("Halo") :: GuiObject?
    if halo == nil and zoneFrame == DialFrame then
        halo = RingHalo
    end
    local token = (HaloTokens[zoneFrame] or 0) + 1
    HaloTokens[zoneFrame] = token
    if halo then
        halo.Visible = true
    end
    local flashToken = (HitFlashTokens[zoneFrame] or 0) + 1
    HitFlashTokens[zoneFrame] = flashToken

    local callout = EnsureHitCallout()
    if score == SharedMath.SCORE_PERFECT then
        callout.Text = "PERFECT"
    elseif score == SharedMath.SCORE_GREAT then
        callout.Text = "GREAT"
    elseif score == SharedMath.SCORE_GOOD then
        callout.Text = "GOOD"
    else
        callout.Text = "MISS"
    end
    callout.TextColor3 = ScoreColour(score)
    callout.Visible = true

    task.delay(HALO_DURATION, function()
        if HaloTokens[zoneFrame] == token and halo then
            halo.Visible = false
        end
    end)
    task.delay(HIT_FLASH_DURATION, function()
        if HitFlashTokens[zoneFrame] == flashToken then
            if HitCallout then
                HitCallout.Visible = false
            end
        end
    end)
end

local function PaintNeedle(color: Color3)
    Needle.BackgroundColor3 = color
    local tip = Needle:FindFirstChild("Tip")
    if tip and tip:IsA("Frame") then
        tip.BackgroundColor3 = color
    end
end

local function ApplyLocalMiss(rotationId: number)
    if InputByRotation[rotationId] ~= nil then
        return
    end
    InputByRotation[rotationId] = SharedMath.SCORE_MISS
    HasClickedThisRotation = true
    LastClickScore = SharedMath.SCORE_MISS
    LocalStreak = 0
    LocalBotStreak = 0
    FrozenP1Streak = 0
    FrozenP2Streak = 0
    ApplyStreakZoneWidths(0, 0)
    PaintNeedle(ScoreColour(SharedMath.SCORE_MISS))
    FlashHitZone(DialFrame, SharedMath.SCORE_MISS)
    AppendFist(TopBanner, SharedMath.SCORE_MISS)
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

    if ActiveRenderRotationId < 1 then
        ActiveRenderRotationId = 1
        RotationStartTime = StartTime
        FrozenP1Streak = LocalStreak
        FrozenP2Streak = LocalBotStreak
        RotationDuration = SharedMath.GetRotationDuration(FrozenP1Streak)
        HasClickedThisRotation = InputByRotation[1] ~= nil
        PaintNeedle(CHALK_WHITE)
        UpdateZoneVisuals(1)
        ApplyStreakZoneWidths(FrozenP1Streak, FrozenP2Streak)
    end

    RotationDuration = SharedMath.GetRotationDuration(FrozenP1Streak)
    while now >= RotationStartTime + RotationDuration do
        if not HasClickedThisRotation then
            ApplyLocalMiss(ActiveRenderRotationId)
        end
        RotationStartTime += RotationDuration
        ActiveRenderRotationId += 1
        FrozenP1Streak = LocalStreak
        FrozenP2Streak = LocalBotStreak
        RotationDuration = SharedMath.GetRotationDuration(FrozenP1Streak)
        HasClickedThisRotation = InputByRotation[ActiveRenderRotationId] ~= nil
        PaintNeedle(CHALK_WHITE)
        UpdateZoneVisuals(ActiveRenderRotationId)
        ApplyStreakZoneWidths(FrozenP1Streak, FrozenP2Streak)
    end

    if not HasClickedThisRotation and ActiveRenderRotationId >= 1 then
        local needleAngle = SharedMath.GetNeedleAngle(now, RotationStartTime, RotationDuration)
        local targetAngle = SharedMath.GetTargetAngle(MasterSeed, ActiveRenderRotationId)
        if SharedMath.HasNeedlePassedZone(needleAngle, targetAngle, FrozenP1Streak, FrozenP2Streak) then
            ApplyLocalMiss(ActiveRenderRotationId)
        end
    end

    NeedleHolder.Rotation = SharedMath.GetNeedleAngle(now, RotationStartTime, RotationDuration)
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

    local clickRotId = ActiveRenderRotationId
    if clickRotId < 1 then
        return
    end
    if InputByRotation[clickRotId] ~= nil then
        return
    end
    local currentNeedle = SharedMath.GetNeedleAngle(now, RotationStartTime, RotationDuration)
    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, clickRotId)

    local clickSound = SoundService:FindFirstChild("ClickSound") :: Sound?

    LastClickScore = SharedMath.ScoreFromNeedle(currentNeedle, targetAngle, FrozenP1Streak, FrozenP2Streak)
    InputByRotation[clickRotId] = LastClickScore
    PaintNeedle(ScoreColour(LastClickScore))
    if LastClickScore == SharedMath.SCORE_PERFECT then
        FlashHitZone(ZonePerfect, LastClickScore)
    elseif LastClickScore == SharedMath.SCORE_GREAT then
        FlashHitZone(ZoneMiss, LastClickScore)
    elseif LastClickScore == SharedMath.SCORE_GOOD then
        FlashHitZone(ZoneGood, LastClickScore)
    else
        FlashHitZone(DialFrame, LastClickScore)
    end
    LocalStreak = SharedMath.NextStreak(LocalStreak, LastClickScore)
    ApplyStreakZoneWidths(LocalStreak, LocalBotStreak)
    if clickSound then
        pcall(function()
            clickSound:Play()
        end)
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
    function(
        startTime: number,
        seed: number,
        p1Id: number,
        p2Id: number,
        isBotMatch: boolean,
        tablePosition: Vector3,
        winMargin: any
    )
        StartTime = startTime
        MasterSeed = seed
        if typeof(winMargin) == "number" and winMargin > 0 then
            WinMargin = winMargin
        else
            WinMargin = SharedMath.WIN_MARGIN_MEDIUM
        end
        ActiveRenderRotationId = 0
        HasClickedThisRotation = false
        MatchActive = true
        LastClickScore = SharedMath.SCORE_MISS
        LocalStreak = 0
        LocalBotStreak = 0
        FrozenP1Streak = 0
        FrozenP2Streak = 0
        RotationStartTime = startTime
        RotationDuration = SharedMath.GetRotationDuration(0)
        InputByRotation = {}
        NextHistoryRotation = 1
        ApplyStreakZoneWidths(0, 0)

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
            EnsureAdvantageHud()
            UpdateAdvantageStatus(0)
            EndMatchBanner.Visible = false
            -- Invalidate any pending dismiss timer from the previous match's "GO!".
            CountdownToken += 1
            HexagonCountdown.Visible = true
            CountdownLabel.Text = ""
            SetHowToHintVisible(false)
            EnterTable2DView(tablePosition)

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

SyncMomentum.OnClientEvent:Connect(
    function(newMomentum: number, p1Streak: any, p2Streak: any, p1Score: any, p2Score: any)
        local wrestleTable = Workspace:FindFirstChild("WrestleTable")
        if wrestleTable then
            local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
            WrestleVisuals.ApplyMomentumTilt(armJoint, newMomentum, WinMargin)
        end

        if MomentumBarFill then
            local span = math.max(WinMargin * 2, 2)
            local fillRatio = 0.5 + (newMomentum / span)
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
            UpdateAdvantageStatus(myAdvantage)
        end

        if MatchActive and LocalPlayerRole > 0 then
            local myScore = InputByRotation[NextHistoryRotation]
            if myScore == nil then
                myScore = SharedMath.SCORE_MISS
                AppendFist(TopBanner, myScore)
                InputByRotation[NextHistoryRotation] = myScore
            end
            NextHistoryRotation += 1

            local opponentScore = p2Score
            if LocalPlayerRole == 2 then
                opponentScore = p1Score
            end
            if typeof(opponentScore) ~= "number" then
                opponentScore = SharedMath.SCORE_MISS
            end

            AppendFist(BottomBanner, opponentScore)

            LastClickScore = SharedMath.SCORE_MISS
            if LocalPlayerRole == 1 then
                if typeof(p1Streak) == "number" then
                    LocalStreak = p1Streak
                end
                if typeof(p2Streak) == "number" then
                    LocalBotStreak = p2Streak
                end
            elseif LocalPlayerRole == 2 then
                if typeof(p2Streak) == "number" then
                    LocalStreak = p2Streak
                end
                if typeof(p1Streak) == "number" then
                    LocalBotStreak = p1Streak
                end
            end
            ApplyStreakZoneWidths(LocalStreak, LocalBotStreak)
        end
    end
)

SyncMatchEnd.OnClientEvent:Connect(function(winnerId: number, isBotWinner: boolean, aborted: any)
    MatchActive = false
    DialFrame.Visible = false
    MomentumBarContainer.Visible = false
    TopBanner.Visible = false
    BottomBanner.Visible = false

    -- SyncMatchEnd:FireAllClients fires for every connected player, not just the two
    -- who sat at this table -- gate the banner the same way SyncMatchStart gates the
    -- dial, or every player on the server sees every match's result banner.
    -- An abort is not a finished match: restore roam, do not show DRAW.
    if aborted == true then
        LocalPlayerRole = 0
        ContextActionService:UnbindAction(ACTION_BLOCK_JUMP)
        local wrestleTable = Workspace:FindFirstChild("WrestleTable")
        if wrestleTable then
            local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
            WrestleVisuals.ResetTilt(armJoint)
        end
        ExitTable2DView()
        SetHowToHintVisible(true)
        return
    end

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

    ExitTable2DView()
    SetHowToHintVisible(true)

    task.delay(2.0, function()
        EndMatchBanner.Visible = false
    end)
end)

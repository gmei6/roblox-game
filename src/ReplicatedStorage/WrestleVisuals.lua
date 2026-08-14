-- Path: src/ReplicatedStorage/WrestleVisuals.lua
-- ClassName: ModuleScript

local TweenService = game:GetService("TweenService")
local WrestleVisuals = {}

local TWEEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local baseCFrames: { [BasePart]: CFrame } = {}

function WrestleVisuals.ApplyMomentumTilt(armJointPart: BasePart?, momentum: number, winMargin: number?)
    if not armJointPart then
        return
    end

    if not baseCFrames[armJointPart] then
        baseCFrames[armJointPart] = armJointPart.CFrame
    end

    local baseCFrame = baseCFrames[armJointPart]
    local span = math.max(winMargin or 5, 1)
    local targetDegrees = math.clamp((momentum / span) * 45, -45, 45)
    -- Pitch around X so a side camera at +X sees the arm lean toward the
    -- winning side (positive momentum = human, leans toward the bot at -X).
    local targetCFrame = baseCFrame * CFrame.Angles(math.rad(-targetDegrees), 0, 0)

    TweenService:Create(armJointPart, TWEEN_INFO, { CFrame = targetCFrame }):Play()
end

function WrestleVisuals.ResetTilt(armJointPart: BasePart?)
    if not armJointPart then
        return
    end

    if not baseCFrames[armJointPart] then
        baseCFrames[armJointPart] = armJointPart.CFrame
    end

    TweenService:Create(armJointPart, TWEEN_INFO, { CFrame = baseCFrames[armJointPart] }):Play()
end

return WrestleVisuals

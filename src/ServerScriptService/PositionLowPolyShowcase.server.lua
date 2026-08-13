-- Path: src/ServerScriptService/PositionLowPolyShowcase.server.lua
-- ClassName: Script
-- RunContext: Legacy

-- One-time placement pass for the manually-imported low-poly showcase items
-- (Chair, IndustrialConsoleTerminal, RoundMetalTable). These were imported via
-- Studio's Import 3D, not Rojo, so their starting size/position/rotation is
-- whatever Studio happened to import them at. TripoSR's raw mesh coordinates
-- are normalized to roughly a 1-2 unit cube, which Studio's importer takes
-- literally as studs, so everything comes in far smaller than real-world
-- scale -- each item is scaled up to a target height (studs) before placement.
--
-- Rests each item on the baseplate (Y=0 top surface), spread out near
-- SpawnLocation.

local Workspace = game:GetService("Workspace")

local FLOOR_Y = 0 -- Baseplate top surface (Position.Y -10 + Size.Y/2 10)
local BASE_Z = 30 -- near SpawnLocation (0, 0.5, 14) for easy access

local PLACEMENTS = {
    { name = "Chair", x = -25, z = BASE_Z, targetHeight = 6 },
    { name = "IndustrialConsoleTerminal", x = 0, z = BASE_Z, targetHeight = 10 },
    { name = "RoundMetalTable", x = 25, z = BASE_Z, targetHeight = 6 },
}

-- TripoSR's mesh coordinates use a different "up" axis than Roblox (Y-up),
-- so items import tipped over onto their side. Rotate about X to correct it
-- -- applied before measuring/scaling so the bounding box reflects the
-- corrected, upright orientation, not the tipped-over import one. +90 (not
-- -90) because -90 landed items upside down.
local UP_AXIS_CORRECTION = CFrame.Angles(math.rad(90), 0, 0)

local function scaleAndPlace(model: Model, x: number, z: number, targetHeight: number)
    local pivot = model:GetPivot()
    local correctedRotation = (pivot - pivot.Position) * UP_AXIS_CORRECTION
    model:PivotTo(CFrame.new(pivot.Position) * correctedRotation)

    local _, bboxSize = model:GetBoundingBox()
    if bboxSize.Y > 0 then
        model:ScaleTo(model:GetScale() * (targetHeight / bboxSize.Y))
    end

    local bboxCFrame, scaledSize = model:GetBoundingBox()
    local bottomY = bboxCFrame.Position.Y - scaledSize.Y / 2
    pivot = model:GetPivot()
    local newY = pivot.Position.Y + (FLOOR_Y - bottomY)
    model:PivotTo(CFrame.new(x, newY, z) * correctedRotation)

    -- Studio's Import 3D leaves parts unanchored, so without this, gravity
    -- moves them again right after this script sets their position.
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = true
        end
    end
end

for _, placement in PLACEMENTS do
    local model = Workspace:FindFirstChild(placement.name)
    if model and model:IsA("Model") then
        scaleAndPlace(model, placement.x, placement.z, placement.targetHeight)
    else
        warn(`PositionLowPolyShowcase: could not find Model "{placement.name}" in Workspace`)
    end
end

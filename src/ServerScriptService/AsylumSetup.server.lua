-- Path: src/ServerScriptService/AsylumSetup.server.lua
-- ClassName: Script
-- RunContext: Legacy

-- Cold War Asylum Setup Script.
-- Runs once at server start to build the full asylum aesthetic on top of the static
-- BrutalistHub_Scaffold geometry (defined in default.project.json): applies
-- cinderblock/linoleum/rusted-metal materials to the scaffold, builds a roof with vents
-- and trim, creates fluorescent light fixtures, spawns clutter props (CRTs, trays,
-- pipes, fences, papers, etc.), reskins existing furniture to rusted metal, and sets
-- oppressive global lighting/atmosphere. This lives as a runtime script rather than
-- hand-flattened JSON -- the same static-JSON-for-fixed-geometry /
-- .server.lua-for-generated-content split this project already uses for
-- ChessBoardInit.server.lua.
--
-- NOTE on MaterialVariant: every `part.MaterialVariant = "..."` assignment below (and
-- the "MaterialVariant" properties captured statically on BrutalistHub_Scaffold parts in
-- default.project.json) refers to a MaterialVariant name that has never been registered
-- anywhere in this project via MaterialService -- there is no Studio-authored Material
-- Manager entry and no `MaterialService:CreateMaterialVariant(...)` call in this codebase.
-- Roblox only renders a MaterialVariant's distinct look when a MaterialVariant instance
-- of that exact name is registered; otherwise the assignment is a silent no-op and the
-- part renders using its base `Material` Enum's default appearance. These lines are kept
-- for a faithful conversion of the source script/scaffold, but they are currently inert:
-- the actual visual result comes entirely from the `Material` Enum + `Color` values set
-- below. Registering real MaterialVariants would additionally require Color/Metalness/
-- Normal/Roughness map image assets uploaded to Roblox, which isn't achievable from this
-- codebase alone (the same constraint this project already ran into with PBR textures).

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

--==========================================================================
-- 1. APPLY MATERIALS & COLORS TO SCAFFOLD
--==========================================================================

local scaffold = Workspace:FindFirstChild("BrutalistHub_Scaffold")
if not scaffold then
    warn("BrutalistHub_Scaffold not found -- skipping scaffold materials")
end

local COLORS = {
    cellGreen = Color3.fromRGB(78, 88, 68),
    hubBlue = Color3.fromRGB(88, 108, 118),
    cafeteriaYellow = Color3.fromRGB(95, 88, 62),
    entranceGrey = Color3.fromRGB(72, 75, 72),
    perimDark = Color3.fromRGB(48, 50, 44),
    floorDark = Color3.fromRGB(42, 42, 38),
    floorMed = Color3.fromRGB(58, 58, 52),
    floorAtrium = Color3.fromRGB(52, 55, 50),
    metalCold = Color3.fromRGB(62, 64, 60),
    lintelDark = Color3.fromRGB(38, 38, 36),
    stairDark = Color3.fromRGB(45, 45, 42),
}

local areaColors = {
    Engineer_Rigs_Floor = COLORS.floorDark,
    Cosmetics_Barber_Floor = COLORS.floorMed,
    Left_Cell_Blocks_Floor = COLORS.floorDark,
    Atrium_Courtyard_Floor = COLORS.floorAtrium,
    Right_Cell_Blocks_Floor = COLORS.floorDark,
    Lounge_Future_Floor = COLORS.floorMed,
    Main_Entrance_Reception_Floor = COLORS.floorMed,
    Cafeteria_Nurse_Floor = COLORS.floorDark,
    Reborn_Doors_Exit_Floor = COLORS.floorDark,
}

if scaffold then
    for _, part in scaffold:GetDescendants() do
        if part:IsA("BasePart") then
            local name = part.Name
            local lowerName = string.lower(name)

            if string.find(lowerName, "floor") then
                part.Material = Enum.Material.SmoothPlastic
                part.MaterialVariant = "linoleum_checkerboard"
                part.Color = areaColors[name] or COLORS.floorDark
            elseif string.find(lowerName, "wall") then
                part.Material = Enum.Material.Concrete
                part.MaterialVariant = "cinderblock_asylum"
                if string.find(lowerName, "perim") then
                    part.Color = COLORS.perimDark
                else
                    -- Far corners (both axes beyond 75 studs) are always cellGreen, same
                    -- as the catch-all default below -- folded into that default (via the
                    -- `not isFarCorner` guards) rather than duplicated as its own branch,
                    -- since selene's if_same_then_else lint rejects two branches with an
                    -- identical body. Priority order matches the original: far-corner check
                    -- wins over the hub/entrance/cafeteria checks.
                    local pos = part.Position
                    local isFarCorner = math.abs(pos.X) > 75 and math.abs(pos.Z) > 75
                    if not isFarCorner and math.abs(pos.X) < 25 and math.abs(pos.Z) < 25 then
                        part.Color = COLORS.hubBlue
                    elseif not isFarCorner and pos.Z > 75 then
                        part.Color = COLORS.entranceGrey
                    elseif not isFarCorner and pos.Z < -75 then
                        part.Color = COLORS.cafeteriaYellow
                    else
                        part.Color = COLORS.cellGreen
                    end
                end
            elseif string.find(lowerName, "lintel") then
                part.Material = Enum.Material.Concrete
                part.MaterialVariant = "cinderblock_asylum"
                part.Color = COLORS.lintelDark
            elseif string.find(lowerName, "stair") then
                part.Material = Enum.Material.Metal
                part.MaterialVariant = "rusted_metal"
                part.Color = COLORS.stairDark
            elseif
                string.find(lowerName, "armwrestl")
                or string.find(lowerName, "armwrestle")
                or string.find(lowerName, "spawn")
            then
                -- Arm-wrestling-tagged parts and spawn markers share the same rusted-metal
                -- treatment -- merged into one branch (originally two identical-bodied
                -- elseifs, which selene's if_same_then_else lint rejects).
                part.Material = Enum.Material.Metal
                part.MaterialVariant = "rusted_metal"
                part.Color = COLORS.metalCold
            end
        end
    end
end

--==========================================================================
-- 2. BUILD THE ROOF
--==========================================================================

local oldRoof = Workspace:FindFirstChild("Asylum_Roof")
if oldRoof then
    oldRoof:Destroy()
end

local roofFolder = Instance.new("Folder")
roofFolder.Name = "Asylum_Roof"
roofFolder.Parent = Workspace

local minX, maxX = -152.5, 152.5
local minZ, maxZ = -152.5, 152.5
local roofY = 23.0

if scaffold then
    local maxY = -math.huge
    for _, part in scaffold:GetDescendants() do
        if part:IsA("BasePart") then
            maxY = math.max(maxY, part.Position.Y + part.Size.Y / 2)
        end
    end
    roofY = maxY + 1
end

if scaffold then
    for _, part in scaffold:GetDescendants() do
        if part:IsA("BasePart") and string.find(string.lower(part.Name), "floor") then
            local roofPanel = Instance.new("Part")
            roofPanel.Name = "Roof_" .. part.Name
            roofPanel.Size = Vector3.new(part.Size.X, 2, part.Size.Z)
            roofPanel.Position = Vector3.new(part.Position.X, roofY, part.Position.Z)
            roofPanel.Anchored = true
            roofPanel.CanCollide = true
            roofPanel.Material = Enum.Material.Concrete
            roofPanel.MaterialVariant = "asylum_ceiling"
            roofPanel.Color = Color3.fromRGB(32, 32, 30)
            roofPanel.TopSurface = Enum.SurfaceType.Smooth
            roofPanel.BottomSurface = Enum.SurfaceType.Smooth
            roofPanel.Parent = roofFolder
        end
    end
end

local trimThickness = 4
local trimHeight = 3
local trimColor = Color3.fromRGB(25, 25, 23)

local trims = {
    {
        name = "Front",
        size = Vector3.new(maxX - minX + trimThickness, trimHeight, trimThickness),
        pos = Vector3.new((minX + maxX) / 2, roofY + 0.5, minZ - trimThickness / 2),
    },
    {
        name = "Back",
        size = Vector3.new(maxX - minX + trimThickness, trimHeight, trimThickness),
        pos = Vector3.new((minX + maxX) / 2, roofY + 0.5, maxZ + trimThickness / 2),
    },
    {
        name = "Left",
        size = Vector3.new(trimThickness, trimHeight, maxZ - minZ + trimThickness),
        pos = Vector3.new(minX - trimThickness / 2, roofY + 0.5, (minZ + maxZ) / 2),
    },
    {
        name = "Right",
        size = Vector3.new(trimThickness, trimHeight, maxZ - minZ + trimThickness),
        pos = Vector3.new(maxX + trimThickness / 2, roofY + 0.5, (minZ + maxZ) / 2),
    },
}

for _, trim in trims do
    local t = Instance.new("Part")
    t.Name = "RoofTrim_" .. trim.name
    t.Size = trim.size
    t.Position = trim.pos
    t.Anchored = true
    t.CanCollide = true
    t.Material = Enum.Material.Concrete
    t.MaterialVariant = "asylum_ceiling"
    t.Color = trimColor
    t.Parent = roofFolder
end

for i = 1, 4 do
    local vent = Instance.new("Part")
    vent.Name = "RoofVent_" .. i
    vent.Size = Vector3.new(8, 4, 8)
    vent.Position = Vector3.new(minX + (maxX - minX) * (i / 5), roofY + 3, minZ + (maxZ - minZ) * (i / 5))
    vent.Anchored = true
    vent.CanCollide = true
    vent.Material = Enum.Material.Metal
    vent.MaterialVariant = "rusted_metal"
    vent.Color = Color3.fromRGB(55, 50, 45)
    vent.Parent = roofFolder
end

--==========================================================================
-- 3. FLUORESCENT LIGHT FIXTURES
--==========================================================================

local oldLights = Workspace:FindFirstChild("Asylum_Lights")
if oldLights then
    oldLights:Destroy()
end

local lightFolder = Instance.new("Folder")
lightFolder.Name = "Asylum_Lights"
lightFolder.Parent = Workspace

local lightColors = {
    Color3.fromRGB(130, 155, 100),
    Color3.fromRGB(100, 135, 155),
    Color3.fromRGB(155, 140, 80),
}

local fixtureCount = 0
local spacing = 75
local startX = minX + 50
local startZ = minZ + 50
local lightY = 21
local colorIndex = 1

for x = startX, maxX - 25, spacing do
    for z = startZ, maxZ - 25, spacing do
        if x > minX + 20 and x < maxX - 20 and z > minZ + 20 and z < maxZ - 20 then
            local housing = Instance.new("Part")
            housing.Name = "FluorescentFixture_" .. fixtureCount
            housing.Size = Vector3.new(16, 1, 3)
            housing.Position = Vector3.new(x, lightY, z)
            housing.Anchored = true
            housing.CanCollide = false
            housing.Material = Enum.Material.Metal
            housing.Color = Color3.fromRGB(35, 35, 33)
            housing.Transparency = 0.1
            housing.Parent = lightFolder

            local tube = Instance.new("Part")
            tube.Name = "FluorescentTube_" .. fixtureCount
            tube.Size = Vector3.new(14, 0.3, 1.5)
            tube.Position = Vector3.new(x, lightY - 0.5, z)
            tube.Anchored = true
            tube.CanCollide = false
            tube.Material = Enum.Material.Neon
            tube.Color = lightColors[colorIndex]
            tube.Parent = lightFolder

            local light = Instance.new("PointLight")
            light.Name = "FluorescentLight_" .. fixtureCount
            light.Color = lightColors[colorIndex]
            light.Brightness = 12
            light.Range = 100
            light.Shadows = false
            light.Parent = housing

            fixtureCount = fixtureCount + 1
            colorIndex = colorIndex + 1
            if colorIndex > #lightColors then
                colorIndex = 1
            end
        end
    end
end

--==========================================================================
-- 4. ASYLUM PROPS
--==========================================================================

local oldProps = Workspace:FindFirstChild("Asylum_Props")
if oldProps then
    oldProps:Destroy()
end

local propFolder = Instance.new("Folder")
propFolder.Name = "Asylum_Props"
propFolder.Parent = Workspace

local rustedMetal = "rusted_metal"
local rustColor = Color3.fromRGB(85, 62, 45)

local function makePart(
    name: string,
    size: Vector3,
    pos: Vector3,
    color: Color3,
    material: Enum.Material?,
    matVariant: string?
)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.Position = pos
    p.Anchored = true
    p.CanCollide = true
    p.Color = color
    p.Material = material or Enum.Material.Metal
    if matVariant then
        p.MaterialVariant = matVariant
    end
    p.Parent = propFolder
    return p
end

local crtPositions = {
    { x = -100, z = -100, name = "CellBlock_A" },
    { x = -100, z = 0, name = "CellBlock_B" },
    { x = 100, z = 100, name = "Cafeteria" },
    { x = 0, z = 100, name = "Reception" },
}

for _, pos in crtPositions do
    local crt = makePart(
        "CRT_Monitor_" .. pos.name,
        Vector3.new(4, 3.5, 4),
        Vector3.new(pos.x + math.random(-15, 15), 2, pos.z + math.random(-15, 15)),
        Color3.fromRGB(40, 42, 38),
        Enum.Material.Plastic
    )

    local screen = Instance.new("Part")
    screen.Name = "CRT_Screen_" .. pos.name
    screen.Size = Vector3.new(3.2, 2.5, 0.3)
    screen.Position = crt.Position + Vector3.new(0, 0.2, -2.1)
    screen.Anchored = true
    screen.CanCollide = false
    screen.Material = Enum.Material.Neon
    screen.Color = Color3.fromRGB(80, 120, 70)
    screen.Transparency = 0.1
    screen.Parent = propFolder

    local crtLight = Instance.new("PointLight")
    crtLight.Color = Color3.fromRGB(80, 120, 70)
    crtLight.Brightness = 1.5
    crtLight.Range = 12
    crtLight.Shadows = false
    crtLight.Parent = screen
end

for i = 1, 4 do
    local tray = makePart(
        "MedicalTray_" .. i,
        Vector3.new(3, 0.3, 2),
        Vector3.new(100 + math.random(-20, 20), 0.65, 100 + math.random(-20, 20)),
        Color3.fromRGB(160, 158, 150),
        Enum.Material.Metal,
        rustedMetal
    )
    tray.CanCollide = false
end

local pipePositions = {
    { x = -50, z = -50, dir = "x", length = 100 },
    { x = 50, z = 50, dir = "x", length = 100 },
    { x = -50, z = 50, dir = "z", length = 100 },
    { x = 50, z = -50, dir = "z", length = 100 },
}

for _, pipe in pipePositions do
    local pipePart = Instance.new("Part")
    pipePart.Name = "ExposedPipe_" .. pipe.dir .. "_" .. pipe.x .. "_" .. pipe.z
    pipePart.Anchored = true
    pipePart.CanCollide = false
    pipePart.Material = Enum.Material.Metal
    pipePart.MaterialVariant = rustedMetal
    pipePart.Color = rustColor
    if pipe.dir == "x" then
        pipePart.Size = Vector3.new(pipe.length, 1, 1)
        pipePart.Position = Vector3.new(pipe.x, 19, pipe.z)
    else
        pipePart.Size = Vector3.new(1, 1, pipe.length)
        pipePart.Position = Vector3.new(pipe.x, 19, pipe.z)
    end
    pipePart.Parent = propFolder
end

local ductPositions = {
    { x = 0, z = 0, size = Vector3.new(60, 2, 4) },
    { x = 0, z = 100, size = Vector3.new(60, 2, 4) },
    { x = -100, z = 0, size = Vector3.new(4, 2, 60) },
    { x = 100, z = 0, size = Vector3.new(4, 2, 60) },
}

for i, duct in ductPositions do
    local d = makePart(
        "CeilingDuct_" .. i,
        duct.size,
        Vector3.new(duct.x, 20, duct.z),
        Color3.fromRGB(50, 48, 44),
        Enum.Material.Metal,
        rustedMetal
    )
    d.CanCollide = false
end

local fencePositions = {
    { x = -50, z = 0, size = Vector3.new(0.5, 12, 40) },
    { x = 50, z = 0, size = Vector3.new(0.5, 12, 40) },
    { x = 0, z = -50, size = Vector3.new(40, 12, 0.5) },
    { x = 0, z = 50, size = Vector3.new(40, 12, 0.5) },
}

for i, fence in fencePositions do
    local f = makePart(
        "ChainLinkFence_" .. i,
        fence.size,
        Vector3.new(fence.x, 6, fence.z),
        Color3.fromRGB(60, 58, 52),
        Enum.Material.Metal,
        rustedMetal
    )
    f.Transparency = 0.3
end

for i = 1, 12 do
    local paper = makePart(
        "DiscardedPaper_" .. i,
        Vector3.new(0.8, 0.05, 1.1),
        Vector3.new(math.random(-140, 140), 0.55, math.random(-140, 140)),
        Color3.fromRGB(180, 175, 155),
        Enum.Material.Plastic
    )
    paper.CanCollide = false
    paper.Transparency = 0.05
    paper.CFrame = paper.CFrame * CFrame.Angles(0, math.rad(math.random(0, 360)), 0)
end

makePart(
    "ReelToReel_Base",
    Vector3.new(5, 2, 3),
    Vector3.new(-10, 1, 95),
    Color3.fromRGB(45, 42, 38),
    Enum.Material.Plastic
)

for i = 1, 2 do
    local reel = Instance.new("Part")
    reel.Name = "ReelToReel_Reel_" .. i
    reel.Shape = Enum.PartType.Cylinder
    reel.Size = Vector3.new(0.5, 1.5, 1.5)
    reel.Position = Vector3.new(-10 + (i - 1) * 2, 2.5, 95)
    reel.Anchored = true
    reel.CanCollide = false
    reel.Material = Enum.Material.Metal
    reel.MaterialVariant = rustedMetal
    reel.Color = Color3.fromRGB(50, 48, 44)
    reel.Parent = propFolder
end

local cabinetPositions = {
    { x = -145, z = -50 },
    { x = -145, z = 50 },
    { x = 145, z = -50 },
    { x = 145, z = 50 },
    { x = -50, z = 145 },
    { x = 50, z = 145 },
}

for i, cab in cabinetPositions do
    makePart(
        "MetalCabinet_" .. i,
        Vector3.new(4, 8, 3),
        Vector3.new(cab.x, 4, cab.z),
        Color3.fromRGB(55, 58, 50),
        Enum.Material.Metal,
        rustedMetal
    )
end

if scaffold then
    local walls = {}
    for _, part in scaffold:GetDescendants() do
        if part:IsA("BasePart") and string.find(string.lower(part.Name), "wall") then
            table.insert(walls, part)
        end
    end
    for i = 1, 8 do
        if #walls > 0 then
            local wall = walls[math.random(1, #walls)]
            local grime = Instance.new("Part")
            grime.Name = "GrimePatch_" .. i
            grime.Size = Vector3.new(math.random(3, 8), math.random(4, 12), 0.2)
            grime.Position = wall.Position + Vector3.new(math.random(-15, 15), math.random(-5, 5), 2.5)
            grime.Anchored = true
            grime.CanCollide = false
            grime.Material = Enum.Material.SmoothPlastic
            grime.Color = Color3.fromRGB(35, 30, 22)
            grime.Transparency = 0.4
            grime.Parent = propFolder
        end
    end
end

local wallLightPositions = {
    { x = -145, z = 0 },
    { x = 145, z = 0 },
    { x = 0, z = -145 },
    { x = 0, z = 145 },
}

for i, wl in wallLightPositions do
    local fixture = makePart(
        "WallLight_" .. i,
        Vector3.new(0.5, 1, 8),
        Vector3.new(wl.x, 12, wl.z),
        Color3.fromRGB(40, 40, 38),
        Enum.Material.Metal
    )
    fixture.CanCollide = false

    local tube = Instance.new("Part")
    tube.Name = "WallLightTube_" .. i
    tube.Size = Vector3.new(0.3, 0.5, 7)
    tube.Position = Vector3.new(wl.x, 12, wl.z)
    tube.Anchored = true
    tube.CanCollide = false
    tube.Material = Enum.Material.Neon
    tube.Color = Color3.fromRGB(100, 135, 155)
    tube.Parent = propFolder

    local wlight = Instance.new("PointLight")
    wlight.Color = Color3.fromRGB(100, 135, 155)
    wlight.Brightness = 6
    wlight.Range = 50
    wlight.Shadows = false
    wlight.Parent = fixture
end

--==========================================================================
-- 5. RESKIN EXISTING FURNITURE & BASEPLATE
--==========================================================================

for _, model in Workspace:GetChildren() do
    if
        (model.Name == "CentralTable" or model.Name == "SecondaryTable" or model.Name == "WrestleTable")
        and model:IsA("Model")
    then
        for _, part in model:GetDescendants() do
            if part:IsA("BasePart") then
                local ln = string.lower(part.Name)
                if string.find(ln, "top") or string.find(ln, "chess") then
                    part.Material = Enum.Material.Metal
                    part.MaterialVariant = "rusted_metal"
                    part.Color = Color3.fromRGB(50, 50, 47)
                elseif
                    string.find(ln, "bench")
                    or string.find(ln, "seat")
                    or string.find(ln, "bot")
                    or string.find(ln, "head")
                    or string.find(ln, "torso")
                then
                    part.Material = Enum.Material.Metal
                    part.MaterialVariant = "rusted_metal"
                    part.Color = Color3.fromRGB(45, 45, 42)
                elseif string.find(ln, "rivet") then
                    part.Material = Enum.Material.Metal
                    part.MaterialVariant = "rusted_metal"
                    part.Color = Color3.fromRGB(75, 55, 40)
                elseif string.find(ln, "pedestal") or string.find(ln, "base") then
                    part.Material = Enum.Material.Metal
                    part.MaterialVariant = "rusted_metal"
                    part.Color = Color3.fromRGB(48, 48, 45)
                end
            end
        end
    end
end

local baseplate = Workspace:FindFirstChild("Baseplate")
if baseplate and baseplate:IsA("BasePart") then
    baseplate.Color = Color3.fromRGB(28, 28, 25)
    baseplate.Material = Enum.Material.Concrete
    baseplate.MaterialVariant = "asylum_ceiling"
end

--==========================================================================
-- 6. GLOBAL LIGHTING & ATMOSPHERE
--==========================================================================

Lighting.Brightness = 1.5
Lighting.Ambient = Color3.fromRGB(85, 90, 75)
Lighting.OutdoorAmbient = Color3.fromRGB(45, 50, 42)
Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
Lighting.ClockTime = 0
Lighting.GeographicLatitude = 0
Lighting.GlobalShadows = true
Lighting.FogEnd = 600
Lighting.FogStart = 200
Lighting.FogColor = Color3.fromRGB(15, 18, 14)

local existingAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if existingAtmosphere then
    existingAtmosphere:Destroy()
end

local atmosphere = Instance.new("Atmosphere")
atmosphere.Name = "AsylumAtmosphere"
atmosphere.Density = 0.08
atmosphere.Offset = 0.25
atmosphere.Color = Color3.fromRGB(20, 25, 18)
atmosphere.Decay = Color3.fromRGB(80, 75, 50)
atmosphere.Glare = 0
atmosphere.Haze = 0.4
atmosphere.Parent = Lighting

local existingCC = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
if existingCC then
    existingCC:Destroy()
end

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "AsylumColorCorrection"
colorCorrection.Brightness = 0.05
colorCorrection.Contrast = 0.05
colorCorrection.Saturation = -0.15
colorCorrection.TintColor = Color3.fromRGB(180, 190, 165)
colorCorrection.Parent = Lighting

local existingBloom = Lighting:FindFirstChildOfClass("BloomEffect")
if existingBloom then
    existingBloom:Destroy()
end

local bloom = Instance.new("BloomEffect")
bloom.Name = "AsylumBloom"
bloom.Intensity = 0.4
bloom.Size = 8
bloom.Threshold = 0.8
bloom.Parent = Lighting

print("[Asylum Setup] Complete -- roof, lights, props, materials, and atmosphere all applied.")

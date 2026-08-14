-- Path: src/ServerScriptService/HubAccess.server.lua
-- ClassName: Script
-- RunContext: Legacy
--
-- Keep the live WrestleTable playable after the hub scaffold is loaded: the
-- atrium floor sits at y=0.5, which buried the original table and difficulty
-- pads, and the export's decorative table occupied the same origin.

local Workspace = game:GetService("Workspace")

local DECORATIVE_TABLE_NAMES = {
    ArmWrestling_TableTop = true,
    ArmWrestling_Leg_1 = true,
    ArmWrestling_Leg_2 = true,
    ArmWrestling_Leg_3 = true,
    ArmWrestling_Leg_4 = true,
    ArmWrestle_Pad_Left = true,
    ArmWrestle_Pad_Right = true,
}

local DOORWAY_WALLS = {
    Wall_H_Z50_C1_A = true,
    Wall_H_Z50_C1_B = true,
}

-- Atrium floor top is y=0.5. Original table/pads were authored for a bare
-- baseplate at y=0, so lift them onto the hub floor.
local TABLE_LIFT = Vector3.new(0, 1.2, 0)

local scaffold = Workspace:FindFirstChild("BrutalistHub_Scaffold")
if scaffold then
    for _, inst in scaffold:GetDescendants() do
        if inst:IsA("BasePart") and DECORATIVE_TABLE_NAMES[inst.Name] then
            inst:Destroy()
        elseif inst:IsA("BasePart") and DOORWAY_WALLS[inst.Name] then
            local sign = inst.Position.X >= 0 and 1 or -1
            inst.Position = inst.Position + Vector3.new(sign * 12, 0, 0)
        elseif inst:IsA("SpawnLocation") then
            inst.Enabled = false
            inst.Neutral = false
        end
    end
end

local wrestleTable = Workspace:WaitForChild("WrestleTable", 10)
if wrestleTable then
    for _, inst in wrestleTable:GetDescendants() do
        if inst:IsA("BasePart") then
            inst.Position = inst.Position + TABLE_LIFT
        end
    end

    local tableTop = wrestleTable:FindFirstChild("TableTop")
    if tableTop and tableTop:IsA("BasePart") and not tableTop:FindFirstChild("HowToBillboard") then
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "HowToBillboard"
        billboard.Size = UDim2.fromOffset(280, 70)
        billboard.StudsOffset = Vector3.new(0, 4, 0)
        billboard.AlwaysOnTop = true
        billboard.Parent = tableTop

        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
        label.BackgroundTransparency = 0.2
        label.TextColor3 = Color3.fromRGB(211, 211, 211)
        label.TextScaled = true
        label.Font = Enum.Font.GothamBold
        label.Text = "Click Easy / Medium / Hard\nthen press E on the seat"
        label.Parent = billboard
    end
end

local spawnLocation = Workspace:FindFirstChild("SpawnLocation")
if spawnLocation and spawnLocation:IsA("SpawnLocation") then
    spawnLocation.Enabled = true
    spawnLocation.Neutral = true
    spawnLocation.Position = Vector3.new(0, 2, 12)
end

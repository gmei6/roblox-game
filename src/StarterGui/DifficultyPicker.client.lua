-- Path: src/StarterGui/DifficultyPicker.client.lua
-- ClassName: LocalScript

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ShowDifficultySelect = Remotes:WaitForChild("ShowDifficultySelect") :: RemoteEvent
local SelectBotDifficulty = Remotes:WaitForChild("SelectBotDifficulty") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "DifficultyPicker"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.DisplayOrder = 20
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.55)
panel.Size = UDim2.fromOffset(440, 236)
panel.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
panel.BorderSizePixel = 0
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 8)
panelCorner.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(34, 34, 34)
panelStroke.Thickness = 2
panelStroke.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -24, 0, 48)
title.Position = UDim2.fromOffset(12, 12)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(211, 211, 211)
title.Text = "Choose bot difficulty"
title.Parent = panel

local row = Instance.new("Frame")
row.Size = UDim2.new(1, -24, 0, 72)
row.Position = UDim2.fromOffset(12, 80)
row.BackgroundTransparency = 1
row.Parent = panel

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Padding = UDim.new(0, 12)
layout.Parent = row

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, -24, 0, 36)
hint.Position = UDim2.fromOffset(12, 168)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.Gotham
hint.TextScaled = true
hint.TextColor3 = Color3.fromRGB(140, 140, 140)
hint.Text = "Easy first to +1. Medium +3. Hard +5. Walk away to cancel."
hint.Parent = panel

local function makeButton(name: string, color: Color3)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = UDim2.fromOffset(120, 72)
    button.BackgroundColor3 = color
    button.BorderSizePixel = 0
    button.Font = Enum.Font.GothamBold
    button.TextScaled = true
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.Text = name
    button.AutoButtonColor = true
    button.Parent = row
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button
    button.MouseButton1Click:Connect(function()
        gui.Enabled = false
        SelectBotDifficulty:FireServer(name)
    end)
end

makeButton("Easy", Color3.fromRGB(46, 125, 70))
makeButton("Medium", Color3.fromRGB(179, 71, 0))
makeButton("Hard", Color3.fromRGB(139, 0, 0))

ShowDifficultySelect.OnClientEvent:Connect(function(visible: any)
    gui.Enabled = visible == true
    local hintGui = playerGui:FindFirstChild("HowToHint")
    if hintGui and hintGui:IsA("ScreenGui") and visible == true then
        hintGui.Enabled = false
    end
end)

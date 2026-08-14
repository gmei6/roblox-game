-- Path: src/StarterGui/HowToHint.client.lua
-- ClassName: LocalScript

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "HowToHint"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local label = Instance.new("TextLabel")
label.Name = "Hint"
label.Size = UDim2.new(1, 0, 0, 48)
label.Position = UDim2.fromOffset(0, 12)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.fromRGB(211, 211, 211)
label.TextStrokeTransparency = 0.4
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.Text =
    "Sit (E), pick a bot. GOOD is orange, GREAT is red, PERFECT is white. Windows shrink and the needle speeds up on hits. After 3 clean exchanges GOOD drops; after 6 only 8° PERFECT remains."
label.Parent = gui

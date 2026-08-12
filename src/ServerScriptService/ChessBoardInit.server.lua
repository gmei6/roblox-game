-- Path: src/ServerScriptService/ChessBoardInit.server.lua
-- ClassName: Script
-- RunContext: Legacy

-- Procedurally builds the 8x8 checkerboard SurfaceGui onto the SecondaryTable's
-- ChessBoard part (defined statically in default.project.json). This lives as a small
-- runtime script rather than 64 hand-flattened JSON Frame entries -- the same split this
-- project already uses elsewhere (static JSON for fixed geometry, a `.server.lua` for
-- runtime-generated content).

local Workspace = game:GetService("Workspace")

local SecondaryTable = Workspace:WaitForChild("SecondaryTable")
local ChessBoard = SecondaryTable:WaitForChild("ChessBoard") :: BasePart

local GRID_SIZE = 8
local CANVAS_SIZE = 400
local CELL_SIZE = CANVAS_SIZE / GRID_SIZE

-- Chalk-ivory / near-black slate -- consistent with this project's established
-- chalk/institutional accent palette (see .lavish/ui-concept.html and the dial GUI's
-- own near-black/chalk-white tones in default.project.json).
local LIGHT_SQUARE = Color3.fromRGB(205, 198, 182)
local DARK_SQUARE = Color3.fromRGB(24, 22, 20)

local function BuildCheckerPattern()
    local sgui = Instance.new("SurfaceGui")
    sgui.Name = "CheckerPattern"
    sgui.Face = Enum.NormalId.Top
    sgui.CanvasSize = Vector2.new(CANVAS_SIZE, CANVAS_SIZE)
    sgui.LightInfluence = 0
    sgui.Parent = ChessBoard

    for row = 0, GRID_SIZE - 1 do
        for col = 0, GRID_SIZE - 1 do
            local frame = Instance.new("Frame")
            frame.Name = ("Cell_%d_%d"):format(row, col)
            frame.Size = UDim2.fromOffset(CELL_SIZE, CELL_SIZE)
            frame.Position = UDim2.fromOffset(col * CELL_SIZE, row * CELL_SIZE)
            frame.BorderSizePixel = 0
            frame.BackgroundColor3 = if (row + col) % 2 == 0 then LIGHT_SQUARE else DARK_SQUARE
            frame.Parent = sgui
        end
    end
end

BuildCheckerPattern()

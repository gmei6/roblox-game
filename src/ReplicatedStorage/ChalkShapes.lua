-- Path: src/ReplicatedStorage/ChalkShapes.lua
-- ClassName: ModuleScript
--
-- Procedural rasterizer for the three shapes in the approved UI mockup
-- (`.lavish/ui-concept.html`) that Roblox's native GuiObjects simply cannot express:
--
--   * the nested target-zone bands, drawn in the mockup as SVG `stroke-dasharray`
--     arcs on a circle (a Frame can only ever be a rectangle),
--   * the countdown badge, drawn in the mockup with
--     `clip-path: polygon(50% 0%, 100% 25%, 100% 75%, 50% 100%, 0% 75%, 0% 25%)`
--     (UICorner rounds corners, it cannot cut a hexagon),
--   * the fist round-history icon, drawn in the mockup as a `mask-image` over an
--     inline SVG path so it can be tinted per score tier (a Roblox TextLabel cannot
--     tint an emoji glyph -- colour-font fallback ignores TextColor3 entirely).
--
-- Everything is drawn pixel-by-pixel into a runtime EditableImage, so the project
-- keeps its "zero external assets" convention: no rbxassetid is introduced.
--
-- The `Rasterize*` half of the module is pure (buffer in, buffer out) and has no
-- Roblox dependency, so it is exercised directly by tests/ChalkShapes.test.lua under
-- Lune. The `Create*` half wraps it in EditableImage plumbing and returns `nil`
-- rather than erroring when that API is unavailable on the running client, so
-- callers can degrade to a plain-Frame approximation instead of rendering nothing.

local ChalkShapes = {}

local function ToByte(value: number): number
    return math.clamp(math.floor(value * 255 + 0.5), 0, 255)
end

-- Deterministic per-pixel speckle standing in for the mockup's `feTurbulence`
-- chalk-texture filter. `amount` is the maximum fraction of alpha removed.
local function GrainAt(x: number, y: number, seed: number, amount: number): number
    if amount <= 0 then
        return 1
    end
    local n = math.sin(x * 12.9898 + y * 78.233 + seed) * 43758.5453
    return 1 - amount * (n - math.floor(n))
end

--------------------------------------------------------------------------------
-- Pure rasterizers (RGBA8, row-major, no Roblox API surface)
--------------------------------------------------------------------------------

-- Ring arc band, centred on straight up and sweeping symmetrically either side of it.
-- Direct equivalent of the mockup's `<circle class="arc">` + `stroke-dasharray` band:
-- `Radius` is the SVG `r`, `Thickness` is `stroke-width`. `Softness` widens the alpha
-- ramp at the band edges, standing in for the halo keyframes' `filter: blur(2px)`
-- (Roblox has no UI blur).
function ChalkShapes.RasterizeRingArc(config): buffer
    local resolution: number = config.Resolution
    -- buffer.create zero-fills, so every pixel we skip stays fully transparent.
    local buf = buffer.create(resolution * resolution * 4)

    local centre = resolution / 2
    local radius: number = config.Radius
    local halfThickness: number = config.Thickness / 2
    local sweep: number = config.SweepDegrees or 360
    local isFullRing = sweep >= 360
    local halfSweep = sweep / 2
    local edge = math.max(config.Softness or 0, 1)
    local alpha: number = config.Alpha or 1
    local grain: number = config.Grain or 0
    local seed: number = config.GrainSeed or 0

    local colour = config.Color
    local red, green, blue = ToByte(colour.R), ToByte(colour.G), ToByte(colour.B)

    -- Cheap rejection bounds so the expensive sqrt/atan2 only runs inside the annulus.
    local outerBound = (radius + halfThickness + 1) ^ 2
    local innerBound = math.max(radius - halfThickness - 1, 0) ^ 2

    local index = 0
    for y = 0, resolution - 1 do
        local dy = (y + 0.5) - centre
        local dySquared = dy * dy
        for x = 0, resolution - 1 do
            local dx = (x + 0.5) - centre
            local distanceSquared = dx * dx + dySquared
            if distanceSquared <= outerBound and distanceSquared >= innerBound then
                local distance = math.sqrt(distanceSquared)
                local coverage = math.clamp((halfThickness - math.abs(distance - radius)) / edge, 0, 1)
                if coverage > 0 and not isFullRing then
                    -- Clockwise-from-up, matching GuiObject.Rotation's convention so the
                    -- caller can simply set `.Rotation = targetAngle`.
                    local angular = math.abs(math.deg(math.atan2(dx, -dy)))
                    local edgeDegrees = math.deg(edge / math.max(distance, 1))
                    coverage *= math.clamp((halfSweep - angular) / edgeDegrees, 0, 1)
                end
                if coverage > 0 then
                    buffer.writeu8(buf, index, red)
                    buffer.writeu8(buf, index + 1, green)
                    buffer.writeu8(buf, index + 2, blue)
                    buffer.writeu8(buf, index + 3, ToByte(coverage * alpha * GrainAt(x, y, seed, grain)))
                end
            end
            index += 4
        end
    end

    return buf
end

-- Pointy-top hexagon, vertices lifted verbatim from the mockup's clip-path
-- percentages. Drawn as a filled hexagon with a second hexagon inset by
-- `BorderThickness`, reproducing the mockup's outer/inner "double hexagon" badge.
local HEXAGON_POINTS = {
    { 0.5, 0.0 },
    { 1.0, 0.25 },
    { 1.0, 0.75 },
    { 0.5, 1.0 },
    { 0.0, 0.75 },
    { 0.0, 0.25 },
}

function ChalkShapes.RasterizeHexagonBadge(config): buffer
    local width: number = config.Width
    local height: number = config.Height
    local buf = buffer.create(width * height * 4)

    local border: number = config.BorderThickness
    local borderColour = config.BorderColor
    local borderAlpha: number = config.BorderAlpha or 1
    local fillColour = config.FillColor
    local fillAlpha: number = config.FillAlpha or 1
    local grain: number = config.Grain or 0
    local seed: number = config.GrainSeed or 0

    local borderRed, borderGreen, borderBlue = borderColour.R, borderColour.G, borderColour.B
    local fillRed, fillGreen, fillBlue = fillColour.R, fillColour.G, fillColour.B

    -- Precompute each edge as (point on edge, outward unit normal) so the per-pixel
    -- test is a plain convex signed-distance evaluation: max over edges, negative inside.
    local centreX, centreY = width / 2, height / 2
    local edges = {}
    for i, point in HEXAGON_POINTS do
        local nextPoint = HEXAGON_POINTS[(i % #HEXAGON_POINTS) + 1]
        local ax, ay = point[1] * width, point[2] * height
        local bx, by = nextPoint[1] * width, nextPoint[2] * height
        local ex, ey = bx - ax, by - ay
        local length = math.sqrt(ex * ex + ey * ey)
        local nx, ny = ey / length, -ex / length
        if (centreX - ax) * nx + (centreY - ay) * ny > 0 then
            nx, ny = -nx, -ny
        end
        edges[i] = { ax, ay, nx, ny }
    end

    local index = 0
    for y = 0, height - 1 do
        local py = y + 0.5
        for x = 0, width - 1 do
            local px = x + 0.5
            local signedDistance = -math.huge
            for _, edge in edges do
                local d = (px - edge[1]) * edge[3] + (py - edge[2]) * edge[4]
                if d > signedDistance then
                    signedDistance = d
                end
            end
            if signedDistance < 1 then
                local fillWeight = fillAlpha * math.clamp(0.5 - (signedDistance + border), 0, 1)
                local borderWeight = borderAlpha * math.clamp(0.5 - signedDistance, 0, 1)
                local finalAlpha = fillWeight + borderWeight * (1 - fillWeight)
                if finalAlpha > 0 then
                    -- Standard source-over composite of the fill hexagon on the border hexagon.
                    local fillShare = fillWeight / finalAlpha
                    local borderShare = 1 - fillShare
                    buffer.writeu8(buf, index, ToByte(fillRed * fillShare + borderRed * borderShare))
                    buffer.writeu8(buf, index + 1, ToByte(fillGreen * fillShare + borderGreen * borderShare))
                    buffer.writeu8(buf, index + 2, ToByte(fillBlue * fillShare + borderBlue * borderShare))
                    buffer.writeu8(buf, index + 3, ToByte(finalAlpha * GrainAt(x, y, seed, grain)))
                end
            end
            index += 4
        end
    end

    return buf
end

-- The mockup's fist mask, transcribed command-for-command from the inline SVG
-- `<path d="...">` in `.fist`'s mask-image (24x24 viewBox).
local FIST_VIEWBOX = 24
local FIST_BEZIER_SEGMENTS = 10
local FIST_PATH = {
    { "M", 19, 9 },
    { "C", 19, 7, 17.5, 6, 16, 6 },
    { "C", 15.5, 6, 15, 6.2, 14.6, 6.4 },
    { "C", 14.3, 5.6, 13.5, 5, 12.5, 5 },
    { "C", 11.8, 5, 11.2, 5.3, 10.8, 5.8 },
    { "C", 10.4, 5.3, 9.8, 5, 9, 5 },
    { "C", 8.5, 5, 8, 5.2, 7.6, 5.4 },
    { "C", 7.2, 4, 6, 3, 4.5, 3 },
    { "C", 2.6, 3, 1, 4.6, 1, 6.5 },
    { "L", 1, 15 },
    { "L", 6, 21 },
    { "L", 16, 21 },
    { "C", 18.2, 21, 20, 19.2, 20, 17 },
    { "L", 20, 9 },
}

local function FlattenFistPath(scale: number)
    local points = {}
    local currentX, currentY = 0, 0
    for _, command in FIST_PATH do
        if command[1] == "C" then
            local x1, y1 = command[2] * scale, command[3] * scale
            local x2, y2 = command[4] * scale, command[5] * scale
            local x3, y3 = command[6] * scale, command[7] * scale
            for step = 1, FIST_BEZIER_SEGMENTS do
                local t = step / FIST_BEZIER_SEGMENTS
                local u = 1 - t
                local px = u * u * u * currentX + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3
                local py = u * u * u * currentY + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3
                table.insert(points, { px, py })
            end
            currentX, currentY = x3, y3
        else
            currentX, currentY = command[2] * scale, command[3] * scale
            table.insert(points, { currentX, currentY })
        end
    end
    return points
end

-- Adds the exact horizontal coverage of the span [x0, x1) into a per-column accumulator.
local function AddSpan(coverage: { number }, x0: number, x1: number, weight: number, size: number)
    x0 = math.max(x0, 0)
    x1 = math.min(x1, size)
    if x1 <= x0 then
        return
    end
    for column = math.floor(x0), math.ceil(x1) - 1 do
        local left = math.max(x0, column)
        local right = math.min(x1, column + 1)
        if right > left then
            coverage[column + 1] += (right - left) * weight
        end
    end
end

-- Renders the fist as an opaque-white silhouette with an anti-aliased alpha edge,
-- so an ImageLabel can tint it per score tier via ImageColor3 -- which is exactly
-- what the mockup does with `background-color` showing through its mask-image.
function ChalkShapes.RasterizeFist(config): buffer
    local size: number = config.Resolution
    local subsamples: number = config.Subsamples or 4
    local buf = buffer.create(size * size * 4)

    local points = FlattenFistPath(size / FIST_VIEWBOX)
    local coverage = table.create(size, 0)
    local crossings = {}

    local index = 0
    for y = 0, size - 1 do
        for column = 1, size do
            coverage[column] = 0
        end
        for sub = 0, subsamples - 1 do
            local sampleY = y + (sub + 0.5) / subsamples
            table.clear(crossings)
            for i, point in points do
                local nextPoint = points[(i % #points) + 1]
                local y1, y2 = point[2], nextPoint[2]
                if (y1 <= sampleY and y2 > sampleY) or (y2 <= sampleY and y1 > sampleY) then
                    local t = (sampleY - y1) / (y2 - y1)
                    table.insert(crossings, point[1] + t * (nextPoint[1] - point[1]))
                end
            end
            table.sort(crossings)
            for i = 1, #crossings - 1, 2 do
                AddSpan(coverage, crossings[i], crossings[i + 1], 1 / subsamples, size)
            end
        end
        for x = 0, size - 1 do
            local alpha = coverage[x + 1]
            if alpha > 0 then
                buffer.writeu8(buf, index, 255)
                buffer.writeu8(buf, index + 1, 255)
                buffer.writeu8(buf, index + 2, 255)
                buffer.writeu8(buf, index + 3, ToByte(math.min(alpha, 1)))
            end
            index += 4
        end
    end

    return buf
end

--------------------------------------------------------------------------------
-- EditableImage plumbing
--------------------------------------------------------------------------------

-- EditableImages live outside the DataModel, so nothing but this table keeps them from
-- being collected out from under the ImageLabels that display them. It hangs off the
-- module, not a file-local, so the retention is deliberate and visible.
ChalkShapes.RetainedImages = {}

-- Returns nil (never errors) if this client cannot create EditableImages, so callers
-- can fall back to the plain-Frame approximation instead of rendering nothing.
local function ToContent(buf: buffer, width: number, height: number)
    local ok, content = pcall(function()
        local AssetService = game:GetService("AssetService")
        local image = AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
        image:WritePixelsBuffer(Vector2.zero, Vector2.new(width, height), buf)
        table.insert(ChalkShapes.RetainedImages, image)
        return Content.fromObject(image)
    end)
    if not ok then
        return nil
    end
    return content
end

function ChalkShapes.CreateRingArc(config)
    return ToContent(ChalkShapes.RasterizeRingArc(config), config.Resolution, config.Resolution)
end

function ChalkShapes.CreateHexagonBadge(config)
    return ToContent(ChalkShapes.RasterizeHexagonBadge(config), config.Width, config.Height)
end

function ChalkShapes.CreateFist(config)
    return ToContent(ChalkShapes.RasterizeFist(config), config.Resolution, config.Resolution)
end

return ChalkShapes

-- tests/ChalkShapes.test.lua
--
-- Covers the pure rasterizers in ChalkShapes: they are the only proof, outside a live
-- Studio session, that the arc bands are actually curved and angled correctly, that the
-- countdown badge is actually a hexagon, and that the fist silhouette actually has a
-- fist's outline. The EditableImage plumbing on top of them cannot be exercised here.
local ChalkShapes = require("../src/ReplicatedStorage/ChalkShapes")

local failures = 0

local function check(name: string, condition: boolean)
    if condition then
        print(string.format("PASS %s", name))
    else
        failures += 1
        print(string.format("FAIL %s", name))
    end
end

-- Alpha of the pixel at (x, y) in an RGBA8 buffer of the given width, as 0..1.
local function alphaAt(buf: buffer, width: number, x: number, y: number): number
    return buffer.readu8(buf, (y * width + x) * 4 + 3) / 255
end

local function channelsAt(buf: buffer, width: number, x: number, y: number)
    local index = (y * width + x) * 4
    return buffer.readu8(buf, index), buffer.readu8(buf, index + 1), buffer.readu8(buf, index + 2)
end

-- Samples the band alpha at `degrees` clockwise from straight up, on the arc centreline.
local function sampleArc(buf: buffer, resolution: number, radius: number, degrees: number): number
    local radians = math.rad(degrees)
    local centre = resolution / 2
    local x = math.floor(centre + math.sin(radians) * radius)
    local y = math.floor(centre - math.cos(radians) * radius)
    return alphaAt(buf, resolution, x, y)
end

--------------------------------------------------------------------------------
-- Ring arcs
--------------------------------------------------------------------------------

local RESOLUTION = 320
local RADIUS = 144
local THICKNESS = 32

local arc = ChalkShapes.RasterizeRingArc({
    Resolution = RESOLUTION,
    Radius = RADIUS,
    Thickness = THICKNESS,
    SweepDegrees = 60,
    Color = { R = 1, G = 0.5, B = 0 },
})

check("arc is opaque on its centreline at 0 degrees", sampleArc(arc, RESOLUTION, RADIUS, 0) > 0.95)
check("arc is opaque just inside its clockwise edge", sampleArc(arc, RESOLUTION, RADIUS, 27) > 0.95)
check("arc is opaque just inside its anticlockwise edge", sampleArc(arc, RESOLUTION, RADIUS, -27) > 0.95)
check("arc is empty past its clockwise edge", sampleArc(arc, RESOLUTION, RADIUS, 40) == 0)
check("arc is empty past its anticlockwise edge", sampleArc(arc, RESOLUTION, RADIUS, -40) == 0)
check("arc is empty opposite the sweep", sampleArc(arc, RESOLUTION, RADIUS, 180) == 0)

-- Curvature: the band must follow the circle, so it is present at the band radius and
-- absent both nearer the centre and nearer the rim. A straight spoke would fail the
-- inner sample, because a spoke runs all the way in to the centre.
check("arc is empty inside the band radius", sampleArc(arc, RESOLUTION, RADIUS - THICKNESS, 0) == 0)
check("arc is empty at the centre", alphaAt(arc, RESOLUTION, RESOLUTION // 2, RESOLUTION // 2) == 0)
check("arc reaches its inner edge", sampleArc(arc, RESOLUTION, RADIUS - THICKNESS / 2 + 2, 0) > 0.9)
check("arc reaches its outer edge", sampleArc(arc, RESOLUTION, RADIUS + THICKNESS / 2 - 2, 0) > 0.9)

-- The dial's band runs right up to the edge of its canvas, so the "nothing beyond the
-- outer edge" case needs an arc with room to spare around it.
local insetArc = ChalkShapes.RasterizeRingArc({
    Resolution = RESOLUTION,
    Radius = 100,
    Thickness = 20,
    SweepDegrees = 60,
    Color = { R = 1, G = 1, B = 1 },
})
check("arc is empty outside the band radius", sampleArc(insetArc, RESOLUTION, 130, 0) == 0)
check("arc is empty inside the inset band radius", sampleArc(insetArc, RESOLUTION, 70, 0) == 0)

local fullRing = ChalkShapes.RasterizeRingArc({
    Resolution = RESOLUTION,
    Radius = RADIUS,
    Thickness = THICKNESS,
    Color = { R = 0.2, G = 0.2, B = 0.2 },
    Alpha = 0.4,
})
check("full ring closes all the way round", sampleArc(fullRing, RESOLUTION, RADIUS, 180) > 0.35)
check("full ring honours its alpha", sampleArc(fullRing, RESOLUTION, RADIUS, 90) < 0.45)

local softArc = ChalkShapes.RasterizeRingArc({
    Resolution = RESOLUTION,
    Radius = RADIUS,
    Thickness = THICKNESS,
    SweepDegrees = 60,
    Softness = 10,
    Color = { R = 1, G = 1, B = 1 },
})
-- The halo's soft edge must actually ramp, not cut, or it is just a second hard band.
local softEdge = sampleArc(softArc, RESOLUTION, RADIUS + THICKNESS / 2 - 3, 0)
check("soft arc ramps down at its edge", softEdge > 0 and softEdge < 0.7)

--------------------------------------------------------------------------------
-- Hexagon badge
--------------------------------------------------------------------------------

local HEX_WIDTH, HEX_HEIGHT = 240, 276
local hexagon = ChalkShapes.RasterizeHexagonBadge({
    Width = HEX_WIDTH,
    Height = HEX_HEIGHT,
    BorderThickness = 8,
    BorderColor = { R = 0.549, G = 0.549, B = 0.549 },
    BorderAlpha = 0.7,
    FillColor = { R = 0.039, G = 0.039, B = 0.039 },
    FillAlpha = 1,
})

check("hexagon is filled at its centre", alphaAt(hexagon, HEX_WIDTH, HEX_WIDTH // 2, HEX_HEIGHT // 2) > 0.95)
-- All four corners must be cut away: this is the assertion a rounded rectangle fails.
check("hexagon cuts its top-left corner", alphaAt(hexagon, HEX_WIDTH, 4, 4) == 0)
check("hexagon cuts its top-right corner", alphaAt(hexagon, HEX_WIDTH, HEX_WIDTH - 5, 4) == 0)
check("hexagon cuts its bottom-left corner", alphaAt(hexagon, HEX_WIDTH, 4, HEX_HEIGHT - 5) == 0)
check("hexagon cuts its bottom-right corner", alphaAt(hexagon, HEX_WIDTH, HEX_WIDTH - 5, HEX_HEIGHT - 5) == 0)
-- ... and the six vertices of the clip-path polygon must be occupied.
check("hexagon has its top apex", alphaAt(hexagon, HEX_WIDTH, HEX_WIDTH // 2, 2) > 0.5)
check("hexagon has its bottom apex", alphaAt(hexagon, HEX_WIDTH, HEX_WIDTH // 2, HEX_HEIGHT - 3) > 0.5)
check("hexagon has its left waist", alphaAt(hexagon, HEX_WIDTH, 2, HEX_HEIGHT // 2) > 0.5)
check("hexagon has its right waist", alphaAt(hexagon, HEX_WIDTH, HEX_WIDTH - 3, HEX_HEIGHT // 2) > 0.5)

-- The border ring must read as the border colour and the interior as the fill colour.
local borderRed = select(1, channelsAt(hexagon, HEX_WIDTH, 2, HEX_HEIGHT // 2))
local fillRed = select(1, channelsAt(hexagon, HEX_WIDTH, HEX_WIDTH // 2, HEX_HEIGHT // 2))
check("hexagon border is the border colour", borderRed > 120 and borderRed < 160)
check("hexagon interior is the fill colour", fillRed < 20)
check("hexagon border is inset, not the whole badge", alphaAt(hexagon, HEX_WIDTH, 20, HEX_HEIGHT // 2) > 0.95)
check("hexagon interior starts past the border", select(1, channelsAt(hexagon, HEX_WIDTH, 20, HEX_HEIGHT // 2)) < 20)

--------------------------------------------------------------------------------
-- Fist silhouette
--------------------------------------------------------------------------------

local FIST_SIZE = 96
local fist = ChalkShapes.RasterizeFist({ Resolution = FIST_SIZE, Subsamples = 4 })
-- The mockup path spans x 1..20, y 3..21 of a 24-unit viewBox; scale is 4 px per unit.
local function fistAt(vx: number, vy: number): number
    return alphaAt(fist, FIST_SIZE, math.floor(vx * 4), math.floor(vy * 4))
end

check("fist is solid through its palm", fistAt(10, 15) > 0.95)
check("fist is solid across its knuckles", fistAt(12, 8) > 0.95)
check("fist is solid at its lower right", fistAt(15, 19) > 0.95)
check("fist is empty above the knuckles", fistAt(12, 2) == 0)
check("fist is empty below the wrist", fistAt(12, 23) == 0)
check("fist clips its bottom-left heel", fistAt(1.5, 20) == 0)
check("fist is empty left of the path", fistAt(0.2, 12) == 0)
check("fist is empty right of the path", fistAt(23, 12) == 0)
check("fist silhouette is white so ImageColor3 can tint it", select(1, channelsAt(fist, FIST_SIZE, 40, 60)) == 255)

--------------------------------------------------------------------------------

if failures > 0 then
    error(string.format("%d check(s) failed", failures))
end

print("\nAll checks passed successfully")

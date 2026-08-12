-- Path: src/ReplicatedStorage/SharedMath.lua
-- ClassName: ModuleScript

local SharedMath = {}

-- Global Pacing & Timeline Constants
SharedMath.ROTATION_DURATION = 1.2 -- Seconds per full 360-degree sweep (300 deg/sec)
SharedMath.NEEDLE_SPEED = 360.0 / SharedMath.ROTATION_DURATION
SharedMath.MAX_MOMENTUM = 100
SharedMath.MIN_MOMENTUM = -100
SharedMath.MAX_PING_COMPENSATION = 0.25 -- Maximum one-way latency offset allowed (seconds)
SharedMath.PING_BUFFER = 0.30 -- Server batch processing delay post-rotation (seconds)
SharedMath.JITTER_TOLERANCE = 0.15 -- Permissible timing variance window (seconds)
SharedMath.MAX_MATCH_ROTATIONS = 25 -- Hard cap on match length

-- Action Weight Matrix
SharedMath.SCORE_PERFECT = 30
SharedMath.SCORE_GOOD = 12
SharedMath.SCORE_MISS = -20
SharedMath.SCORE_SKIP = -20 -- Hesitation penalty for zero input (equal to miss)

-- Fixed Target Zone Arc Widths (Degrees)
SharedMath.ZONE_WIDTH_GOOD = 60.0 -- 200ms time window at base speed
SharedMath.ZONE_WIDTH_PERFECT = 20.0 -- 66.7ms time window at base speed

-- Deterministically derives target angle (0-359) for any rotation ID via stateless PRNG
function SharedMath.GetTargetAngle(masterSeed: number, rotationId: number): number
    local rng = Random.new(masterSeed + rotationId)
    return rng:NextInteger(0, 359)
end

-- Calculates shortest angular distance between two 0-360 degree headings (returns 0-180)
function SharedMath.GetShortestAngularDistance(angle1: number, angle2: number): number
    local diff = math.abs(angle1 - angle2) % 360
    return math.min(diff, 360 - diff)
end

-- Reconstructs continuous needle angle from absolute timeline (modulo handles negative bounds)
function SharedMath.GetNeedleAngle(currentTime: number, startTime: number): number
    local elapsed = math.max(0, currentTime - startTime)
    return (elapsed * SharedMath.NEEDLE_SPEED) % 360
end

return SharedMath

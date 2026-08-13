-- Path: src/ReplicatedStorage/SharedMath.lua
-- ClassName: ModuleScript

local SharedMath = {}

-- Global Pacing & Timeline Constants
SharedMath.ROTATION_DURATION = 1.6 -- Seconds per full 360-degree sweep (225 deg/sec)
SharedMath.NEEDLE_SPEED = 360.0 / SharedMath.ROTATION_DURATION
SharedMath.MAX_MOMENTUM = 100
SharedMath.MIN_MOMENTUM = -100
SharedMath.MAX_PING_COMPENSATION = 0.25 -- Maximum one-way latency offset allowed (seconds)
SharedMath.PING_BUFFER = 0.30 -- Server batch processing delay post-rotation (seconds)
SharedMath.JITTER_TOLERANCE = 0.15 -- Permissible timing variance window (seconds)
SharedMath.MAX_MATCH_ROTATIONS = 25 -- Hard cap on match length

-- Action Weight Matrix
SharedMath.SCORE_PERFECT = 30 -- white inner field
SharedMath.SCORE_RED = 20 -- red middle field
SharedMath.SCORE_GOOD = 12 -- orange outer field
SharedMath.SCORE_MISS = -20
SharedMath.SCORE_SKIP = -20 -- Hesitation penalty for zero input (equal to miss)
SharedMath.SCORE_IDLE = 0 -- Bot rest turns: no momentum change from the bot

-- Bot only shoves on these rotation intervals (1-based). Between them the bot
-- is idle so advantage does not drip away at a constant rate.
SharedMath.BOT_BURST_INTERVAL_EASY = 4
SharedMath.BOT_BURST_INTERVAL_MEDIUM = 3
SharedMath.BOT_BURST_INTERVAL_HARD = 2

-- Nested target-zone arc widths (degrees), Outlast-style: orange outside, red
-- middle, white inside. Orange is dropped as a player's hit streak grows.
SharedMath.ZONE_WIDTH_ORANGE = 90.0
SharedMath.ZONE_WIDTH_RED = 50.0
SharedMath.ZONE_WIDTH_WHITE = 20.0
-- Legacy aliases used by older UI/tests: good = orange, perfect = white.
SharedMath.ZONE_WIDTH_GOOD = SharedMath.ZONE_WIDTH_ORANGE
SharedMath.ZONE_WIDTH_PERFECT = SharedMath.ZONE_WIDTH_WHITE
-- Consecutive hits before the orange outer field is fully gone.
SharedMath.STREAK_ORANGE_DROP = 3
-- After orange is gone, red shrinks toward this floor (degrees).
SharedMath.ZONE_WIDTH_RED_MIN = 24.0
SharedMath.STREAK_RED_TIGHTEN = 3
-- White also tightens, but never closes.
SharedMath.ZONE_WIDTH_WHITE_MIN = 12.0
SharedMath.STREAK_WHITE_TIGHTEN = 4

function SharedMath.GetZoneWidthsForStreak(streak: number)
    local safeStreak = math.max(0, math.floor(streak))
    local orangeDrop = math.clamp(safeStreak / SharedMath.STREAK_ORANGE_DROP, 0, 1)
    local redT = math.clamp((safeStreak - SharedMath.STREAK_ORANGE_DROP) / SharedMath.STREAK_RED_TIGHTEN, 0, 1)
    local whiteT = math.clamp((safeStreak - SharedMath.STREAK_ORANGE_DROP) / SharedMath.STREAK_WHITE_TIGHTEN, 0, 1)
    return {
        orange = SharedMath.ZONE_WIDTH_ORANGE * (1 - orangeDrop),
        red = SharedMath.ZONE_WIDTH_RED + (SharedMath.ZONE_WIDTH_RED_MIN - SharedMath.ZONE_WIDTH_RED) * redT,
        white = SharedMath.ZONE_WIDTH_WHITE + (SharedMath.ZONE_WIDTH_WHITE_MIN - SharedMath.ZONE_WIDTH_WHITE) * whiteT,
    }
end

function SharedMath.IsHitScore(score: number): boolean
    return score == SharedMath.SCORE_PERFECT or score == SharedMath.SCORE_RED or score == SharedMath.SCORE_GOOD
end

function SharedMath.GetOpenZoneHalfWidth(streak: number): number
    local widths = SharedMath.GetZoneWidthsForStreak(streak)
    local outer = widths.orange
    if outer <= 0 then
        outer = widths.red
    end
    if outer <= 0 then
        outer = widths.white
    end
    return outer / 2
end

-- True once the needle has travelled past the far edge of the open zone this
-- rotation. Waiting for a wrap-around second pass is a miss, even if shortest-arc
-- distance would still land inside the zone.
function SharedMath.HasNeedlePassedZone(needleAngle: number, targetAngle: number, streak: number): boolean
    local half = SharedMath.GetOpenZoneHalfWidth(streak)
    local far = (targetAngle + half) % 360
    if far <= 1e-9 then
        return SharedMath.GetShortestAngularDistance(needleAngle, targetAngle) > half
    end
    return needleAngle > far
end

function SharedMath.ScoreFromNeedle(needleAngle: number, targetAngle: number, streak: number): number
    if SharedMath.HasNeedlePassedZone(needleAngle, targetAngle, streak) then
        return SharedMath.SCORE_MISS
    end
    local angularDistance = SharedMath.GetShortestAngularDistance(needleAngle, targetAngle)
    return SharedMath.ScoreFromAngularDistance(angularDistance, streak)
end

function SharedMath.ScoreFromAngularDistance(angularDistance: number, streak: number): number
    local widths = SharedMath.GetZoneWidthsForStreak(streak)
    if angularDistance <= (widths.white / 2) then
        return SharedMath.SCORE_PERFECT
    elseif angularDistance <= (widths.red / 2) then
        return SharedMath.SCORE_RED
    elseif widths.orange > 0 and angularDistance <= (widths.orange / 2) then
        return SharedMath.SCORE_GOOD
    end
    return SharedMath.SCORE_MISS
end

-- If a rolled score names a field that is already closed (orange at high streak),
-- treat it as a miss so bot and human share the same open-window rule.
function SharedMath.ClampScoreToOpenZones(score: number, streak: number): number
    local widths = SharedMath.GetZoneWidthsForStreak(streak)
    if score == SharedMath.SCORE_GOOD and widths.orange <= 0 then
        return SharedMath.SCORE_MISS
    end
    if score == SharedMath.SCORE_RED and widths.red <= 0 then
        return SharedMath.SCORE_MISS
    end
    return score
end

function SharedMath.NextStreak(currentStreak: number, score: number): number
    if SharedMath.IsHitScore(score) then
        return currentStreak + 1
    end
    return 0
end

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

-- Bot Difficulty Weight Tables
-- Medium is bit-for-bit the original single bot-mode weight table, so a player who never
-- touches the difficulty picker sees zero behavior change. Easy/Hard are a tunable
-- starting point for post-implementation playtesting, not precision-balanced.
SharedMath.BOT_DIFFICULTY_EASY = "Easy"
SharedMath.BOT_DIFFICULTY_MEDIUM = "Medium"
SharedMath.BOT_DIFFICULTY_HARD = "Hard"

local BOT_WEIGHTS_EASY = {
    { score = SharedMath.SCORE_PERFECT, weight = 10 },
    { score = SharedMath.SCORE_GOOD, weight = 20 },
    { score = SharedMath.SCORE_MISS, weight = 40 },
    { score = SharedMath.SCORE_SKIP, weight = 30 },
}
local BOT_WEIGHTS_MEDIUM = {
    { score = SharedMath.SCORE_PERFECT, weight = 30 },
    { score = SharedMath.SCORE_GOOD, weight = 40 },
    { score = SharedMath.SCORE_MISS, weight = 20 },
    { score = SharedMath.SCORE_SKIP, weight = 10 },
}
local BOT_WEIGHTS_HARD = {
    { score = SharedMath.SCORE_PERFECT, weight = 55 },
    { score = SharedMath.SCORE_GOOD, weight = 35 },
    { score = SharedMath.SCORE_MISS, weight = 5 },
    { score = SharedMath.SCORE_SKIP, weight = 5 },
}
SharedMath.BOT_WEIGHTS_BY_DIFFICULTY = {
    [SharedMath.BOT_DIFFICULTY_EASY] = BOT_WEIGHTS_EASY,
    [SharedMath.BOT_DIFFICULTY_MEDIUM] = BOT_WEIGHTS_MEDIUM,
    [SharedMath.BOT_DIFFICULTY_HARD] = BOT_WEIGHTS_HARD,
}

-- Falls back to Medium for an unrecognized or missing difficulty (never trust the caller)
function SharedMath.GetBotWeightsForDifficulty(difficulty: string?)
    return SharedMath.BOT_WEIGHTS_BY_DIFFICULTY[difficulty :: string] or BOT_WEIGHTS_MEDIUM
end

function SharedMath.GetBotBurstInterval(difficulty: string?): number
    if difficulty == SharedMath.BOT_DIFFICULTY_EASY then
        return SharedMath.BOT_BURST_INTERVAL_EASY
    elseif difficulty == SharedMath.BOT_DIFFICULTY_HARD then
        return SharedMath.BOT_BURST_INTERVAL_HARD
    end
    return SharedMath.BOT_BURST_INTERVAL_MEDIUM
end

function SharedMath.IsBotBurstRotation(rotationId: number, difficulty: string?): boolean
    local interval = SharedMath.GetBotBurstInterval(difficulty)
    return rotationId >= 1 and (rotationId % interval) == 0
end

return SharedMath

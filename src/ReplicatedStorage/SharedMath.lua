-- Path: src/ReplicatedStorage/SharedMath.lua
-- ClassName: ModuleScript

local SharedMath = {}

-- Global Pacing & Timeline Constants
SharedMath.ROTATION_DURATION = 1.6 -- Seconds per full 360-degree sweep at streak 0
SharedMath.ROTATION_DURATION_MIN = 0.72
SharedMath.HIT_SPEED_FACTOR = 0.88 -- each non-miss multiplies remaining duration
SharedMath.NEEDLE_SPEED = 360.0 / SharedMath.ROTATION_DURATION
SharedMath.MAX_MOMENTUM = 5
SharedMath.MIN_MOMENTUM = -5
SharedMath.MAX_PING_COMPENSATION = 0.25 -- Maximum one-way latency offset allowed (seconds)
SharedMath.PING_BUFFER = 0.30 -- Server batch processing delay post-rotation (seconds)
SharedMath.JITTER_TOLERANCE = 0.15 -- Permissible timing variance window (seconds)
SharedMath.MAX_MATCH_ROTATIONS = 25 -- Hard cap on match length

-- Hit ranks for punch-for-punch compares. Higher rank wins the exchange by 1.
-- A miss is a two-point swing: misser -1, opponent +1.
SharedMath.SCORE_PERFECT = 3
SharedMath.SCORE_GREAT = 2
SharedMath.SCORE_RED = SharedMath.SCORE_GREAT -- legacy alias for the middle field
SharedMath.SCORE_GOOD = 1
SharedMath.SCORE_MISS = 0
SharedMath.SCORE_SKIP = 0 -- no input is a miss
SharedMath.SCORE_IDLE = 0

SharedMath.WIN_MARGIN_EASY = 1
SharedMath.WIN_MARGIN_MEDIUM = 3
SharedMath.WIN_MARGIN_HARD = 5
SharedMath.BOT_DIFFICULTY_EASY = "Easy"
SharedMath.BOT_DIFFICULTY_MEDIUM = "Medium"
SharedMath.BOT_DIFFICULTY_HARD = "Hard"

-- Next window: 50/50 clockwise vs counterclockwise, then uniform in that span.
SharedMath.TARGET_STEP_CW = 90
SharedMath.TARGET_STEP_CCW = 45

-- Bot only shoves on these rotation intervals (1-based). Between them the bot
-- is idle so advantage does not drip away at a constant rate.
SharedMath.BOT_BURST_INTERVAL_EASY = 4
SharedMath.BOT_BURST_INTERVAL_MEDIUM = 3
SharedMath.BOT_BURST_INTERVAL_HARD = 2

-- Nested target-zone arc widths (degrees). GOOD (orange) starts at 1/6 of the
-- circle. GREAT is red, PERFECT is white. Both-player clean streaks drop GOOD
-- at 3 and GREAT at 6, leaving an 8-degree PERFECT.
SharedMath.ZONE_WIDTH_ORANGE = 60.0
SharedMath.ZONE_WIDTH_RED = 36.0
SharedMath.ZONE_WIDTH_WHITE = 18.0
SharedMath.ZONE_WIDTH_GOOD = SharedMath.ZONE_WIDTH_ORANGE
SharedMath.ZONE_WIDTH_PERFECT = SharedMath.ZONE_WIDTH_WHITE
SharedMath.STREAK_DROP_GOOD = 3
SharedMath.STREAK_DROP_GREAT = 6
SharedMath.ZONE_WIDTH_WHITE_MIN = 8.0
SharedMath.STREAK_ORANGE_DROP = SharedMath.STREAK_DROP_GOOD
SharedMath.ZONE_WIDTH_RED_MIN = 12.0
SharedMath.STREAK_RED_TIGHTEN = 3
SharedMath.STREAK_WHITE_TIGHTEN = 6

local function lerp(a: number, b: number, t: number): number
    return a + (b - a) * math.clamp(t, 0, 1)
end

function SharedMath.GetRotationDuration(hitStreak: number): number
    local safeStreak = math.max(0, math.floor(hitStreak))
    local duration = SharedMath.ROTATION_DURATION * (SharedMath.HIT_SPEED_FACTOR ^ safeStreak)
    return math.max(SharedMath.ROTATION_DURATION_MIN, duration)
end

function SharedMath.GetZoneWidthsForStreak(
    p1Streak: number,
    p2Streak: number?
): { orange: number, red: number, white: number }
    local player = math.max(0, math.floor(p1Streak))
    local other = math.max(0, math.floor(p2Streak or p1Streak))
    local both = math.min(player, other)

    local perfect =
        lerp(SharedMath.ZONE_WIDTH_WHITE, SharedMath.ZONE_WIDTH_WHITE_MIN, player / SharedMath.STREAK_DROP_GREAT)
    local great = lerp(SharedMath.ZONE_WIDTH_RED, SharedMath.ZONE_WIDTH_RED_MIN, player / SharedMath.STREAK_DROP_GREAT)
    local good = lerp(SharedMath.ZONE_WIDTH_ORANGE, 24, player / SharedMath.STREAK_DROP_GOOD)

    if both >= SharedMath.STREAK_DROP_GREAT then
        return { orange = 0, red = 0, white = SharedMath.ZONE_WIDTH_WHITE_MIN }
    end
    if both >= SharedMath.STREAK_DROP_GOOD then
        return { orange = 0, red = great, white = perfect }
    end
    return { orange = good, red = great, white = perfect }
end

function SharedMath.IsHitScore(score: number): boolean
    return score == SharedMath.SCORE_PERFECT or score == SharedMath.SCORE_GREAT or score == SharedMath.SCORE_GOOD
end

function SharedMath.GetHitRank(score: number): number
    if score == SharedMath.SCORE_PERFECT then
        return 3
    elseif score == SharedMath.SCORE_GREAT then
        return 2
    elseif score == SharedMath.SCORE_GOOD then
        return 1
    end
    return 0
end

function SharedMath.IsMissScore(score: number): boolean
    return SharedMath.GetHitRank(score) == 0
end

-- Relative advantage for p1. Better hit +1; miss is -1 for the misser and +1 for
-- the opponent. Equal hits (including both miss) are 0.
function SharedMath.ExchangeDelta(p1Score: number, p2Score: number): number
    local p1Miss = SharedMath.IsMissScore(p1Score)
    local p2Miss = SharedMath.IsMissScore(p2Score)
    if p1Miss and p2Miss then
        return 0
    end
    if p1Miss then
        return -2
    end
    if p2Miss then
        return 2
    end
    local r1 = SharedMath.GetHitRank(p1Score)
    local r2 = SharedMath.GetHitRank(p2Score)
    if r1 > r2 then
        return 1
    elseif r2 > r1 then
        return -1
    end
    return 0
end

function SharedMath.GetWinMargin(difficulty: string?): number
    if difficulty == SharedMath.BOT_DIFFICULTY_EASY then
        return SharedMath.WIN_MARGIN_EASY
    elseif difficulty == SharedMath.BOT_DIFFICULTY_HARD then
        return SharedMath.WIN_MARGIN_HARD
    end
    return SharedMath.WIN_MARGIN_MEDIUM
end

function SharedMath.GetOpenZoneHalfWidth(p1Streak: number, p2Streak: number?): number
    local widths = SharedMath.GetZoneWidthsForStreak(p1Streak, p2Streak)
    local outer = widths.orange
    if outer <= 0 then
        outer = widths.red
    end
    if outer <= 0 then
        outer = widths.white
    end
    return outer / 2
end

function SharedMath.HasNeedlePassedZone(
    needleAngle: number,
    targetAngle: number,
    p1Streak: number,
    p2Streak: number?
): boolean
    local half = SharedMath.GetOpenZoneHalfWidth(p1Streak, p2Streak)
    local far = (targetAngle + half) % 360
    if far <= 1e-9 then
        return SharedMath.GetShortestAngularDistance(needleAngle, targetAngle) > half
    end
    return needleAngle > far
end

function SharedMath.ScoreFromNeedle(
    needleAngle: number,
    targetAngle: number,
    p1Streak: number,
    p2Streak: number?
): number
    if SharedMath.HasNeedlePassedZone(needleAngle, targetAngle, p1Streak, p2Streak) then
        return SharedMath.SCORE_MISS
    end
    local angularDistance = SharedMath.GetShortestAngularDistance(needleAngle, targetAngle)
    return SharedMath.ScoreFromAngularDistance(angularDistance, p1Streak, p2Streak)
end

function SharedMath.ScoreFromAngularDistance(angularDistance: number, p1Streak: number, p2Streak: number?): number
    local widths = SharedMath.GetZoneWidthsForStreak(p1Streak, p2Streak)
    if angularDistance <= (widths.white / 2) then
        return SharedMath.SCORE_PERFECT
    elseif widths.red > 0 and angularDistance <= (widths.red / 2) then
        return SharedMath.SCORE_GREAT
    elseif widths.orange > 0 and angularDistance <= (widths.orange / 2) then
        return SharedMath.SCORE_GOOD
    end
    return SharedMath.SCORE_MISS
end

function SharedMath.ClampScoreToOpenZones(score: number, p1Streak: number, p2Streak: number?): number
    local widths = SharedMath.GetZoneWidthsForStreak(p1Streak, p2Streak)
    if score == SharedMath.SCORE_GOOD and widths.orange <= 0 then
        return SharedMath.SCORE_MISS
    end
    if score == SharedMath.SCORE_GREAT and widths.red <= 0 then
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

function SharedMath.StepTargetAngle(current: number, clockwise: boolean, distance: number): number
    local span = if clockwise then SharedMath.TARGET_STEP_CW else SharedMath.TARGET_STEP_CCW
    local step = math.clamp(distance, 0, span)
    local nextAngle = if clockwise then current + step else current - step
    return ((nextAngle % 360) + 360) % 360
end

-- Walk from a seed-derived start: each later rotation picks CW or CCW with equal
-- chance, then a uniform step in that direction.
function SharedMath.GetTargetAngle(masterSeed: number, rotationId: number): number
    local startRng = Random.new(masterSeed)
    local angle = startRng:NextInteger(0, 359)
    local safeId = math.max(1, math.floor(rotationId))
    if safeId == 1 then
        return angle
    end
    for id = 2, safeId do
        local rng = Random.new(masterSeed + id)
        local clockwise = rng:NextInteger(1, 2) == 1
        local span = if clockwise then SharedMath.TARGET_STEP_CW else SharedMath.TARGET_STEP_CCW
        local distance = rng:NextInteger(0, span)
        angle = SharedMath.StepTargetAngle(angle, clockwise, distance)
    end
    return angle
end

-- Calculates shortest angular distance between two 0-360 degree headings (returns 0-180)
function SharedMath.GetShortestAngularDistance(angle1: number, angle2: number): number
    local diff = math.abs(angle1 - angle2) % 360
    return math.min(diff, 360 - diff)
end

-- Reconstructs continuous needle angle from absolute timeline (modulo handles negative bounds)
function SharedMath.GetNeedleAngle(currentTime: number, startTime: number, rotationDuration: number?): number
    local elapsed = math.max(0, currentTime - startTime)
    local duration = rotationDuration or SharedMath.ROTATION_DURATION
    if duration <= 0 then
        duration = SharedMath.ROTATION_DURATION
    end
    return (elapsed * (360.0 / duration)) % 360
end

-- Bot rolls a quality every rotation (punch for punch). Weights are by difficulty.

local BOT_WEIGHTS_EASY = {
    { score = SharedMath.SCORE_PERFECT, weight = 8 },
    { score = SharedMath.SCORE_GREAT, weight = 18 },
    { score = SharedMath.SCORE_GOOD, weight = 34 },
    { score = SharedMath.SCORE_MISS, weight = 40 },
}
local BOT_WEIGHTS_MEDIUM = {
    { score = SharedMath.SCORE_PERFECT, weight = 22 },
    { score = SharedMath.SCORE_GREAT, weight = 32 },
    { score = SharedMath.SCORE_GOOD, weight = 28 },
    { score = SharedMath.SCORE_MISS, weight = 18 },
}
local BOT_WEIGHTS_HARD = {
    { score = SharedMath.SCORE_PERFECT, weight = 42 },
    { score = SharedMath.SCORE_GREAT, weight = 32 },
    { score = SharedMath.SCORE_GOOD, weight = 18 },
    { score = SharedMath.SCORE_MISS, weight = 8 },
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

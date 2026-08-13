-- tests/SharedMath.test.lua
local SharedMath = require("../src/ReplicatedStorage/SharedMath")

local EPSILON = 1e-6
local failures = 0

local function check(name: string, actual: any, expected: any)
    if actual ~= expected then
        failures += 1
        print(string.format("FAIL %s: expected %s, got %s", name, tostring(expected), tostring(actual)))
    else
        print(string.format("PASS %s", name))
    end
end

local function checkAngleClose(name: string, actual: number, expected: number)
    local delta = SharedMath.GetShortestAngularDistance(actual, expected)
    if delta > EPSILON then
        failures += 1
        print(
            string.format(
                "FAIL %s: expected ~%s, got %s (delta %s)",
                name,
                tostring(expected),
                tostring(actual),
                tostring(delta)
            )
        )
    else
        print(string.format("PASS %s", name))
    end
end

-- 1. GetShortestAngularDistance boundary & wrapping tests
check("distance same angle", SharedMath.GetShortestAngularDistance(10, 10), 0)
check("distance simple 10 to 30", SharedMath.GetShortestAngularDistance(10, 30), 20)
check("distance wraps forward 350 to 10", SharedMath.GetShortestAngularDistance(350, 10), 20)
check("distance wraps backward 10 to 350", SharedMath.GetShortestAngularDistance(10, 350), 20)
check("distance max opposite 0 to 180", SharedMath.GetShortestAngularDistance(0, 180), 180)
check("distance exact boundary 0 to 360", SharedMath.GetShortestAngularDistance(0, 360), 0)
check(
    "distance symmetry check",
    SharedMath.GetShortestAngularDistance(45, 225),
    SharedMath.GetShortestAngularDistance(225, 45)
)

-- 2. GetNeedleAngle continuous timeline tests -- this is the boundary case
-- that broke two separate rejected candidates: a click arriving just AFTER a
-- rotation "ends" must resolve to a small angle just past 0, never get
-- clamped/frozen at exactly 0.
local rot = SharedMath.ROTATION_DURATION
check("needle at t=0", SharedMath.GetNeedleAngle(100, 100), 0)
checkAngleClose("needle at quarter rotation", SharedMath.GetNeedleAngle(100 + rot * 0.25, 100), 90)
checkAngleClose("needle at half rotation", SharedMath.GetNeedleAngle(100 + rot * 0.5, 100), 180)
checkAngleClose("needle at full rotation wrap", SharedMath.GetNeedleAngle(100 + rot, 100), 0)
check("needle past rotation boundary is continuous", SharedMath.GetNeedleAngle(100 + rot + 0.05, 100) > 0, true)
check("needle before start time returns 0", SharedMath.GetNeedleAngle(99.0, 100), 0)

-- 3. Target Angle Determinism (only if the Random datatype is present in the
-- running environment -- Lune does not provide it as a global by default)
-- Luau's typeof() always returns lowercase built-in type names ("userdata", never
-- "UserData"), and the Random *namespace* itself (as opposed to a Random.new()
-- instance) is a plain table in real Roblox -- so the "table" check below is the one
-- that actually matches; pcall is the environment-agnostic fallback either way.
if typeof(Random) == "table" or pcall(function()
    return Random.new(1)
end) then
    local angle1 = SharedMath.GetTargetAngle(12345, 1)
    local angle2 = SharedMath.GetTargetAngle(12345, 1)
    check("target angle seed determinism", angle1 == angle2, true)
    check("target angle within 0-359 range", angle1 >= 0 and angle1 <= 359, true)
else
    print("SKIP TargetAngle PRNG test (Roblox C++ Random engine tested natively in Studio)")
end

-- 4. Bot difficulty weight tables
-- Medium must stay bit-for-bit identical to the original single bot-mode weights so a
-- player who never touches the difficulty picker sees zero behavior change.
local medium = SharedMath.GetBotWeightsForDifficulty(SharedMath.BOT_DIFFICULTY_MEDIUM)
check("bot weights Medium score order is PERFECT/GOOD/MISS/SKIP", medium[1].score, SharedMath.SCORE_PERFECT)
check("bot weights Medium PERFECT matches legacy default", medium[1].weight, 30)
check("bot weights Medium GOOD matches legacy default", medium[2].weight, 40)
check("bot weights Medium MISS matches legacy default", medium[3].weight, 20)
check("bot weights Medium SKIP matches legacy default", medium[4].weight, 10)

local easy = SharedMath.GetBotWeightsForDifficulty(SharedMath.BOT_DIFFICULTY_EASY)
local hard = SharedMath.GetBotWeightsForDifficulty(SharedMath.BOT_DIFFICULTY_HARD)
check("bot weights Easy misses more than Medium", easy[3].weight > medium[3].weight, true)
check("bot weights Hard perfects more than Medium", hard[1].weight > medium[1].weight, true)

check(
    "bot weights unknown difficulty falls back to Medium",
    SharedMath.GetBotWeightsForDifficulty("bogus")[1].weight,
    30
)
check("bot weights nil difficulty falls back to Medium", SharedMath.GetBotWeightsForDifficulty(nil)[1].weight, 30)
check("bot burst Medium interval", SharedMath.GetBotBurstInterval(SharedMath.BOT_DIFFICULTY_MEDIUM), 3)
check("bot burst Easy is slower than Medium", SharedMath.GetBotBurstInterval(SharedMath.BOT_DIFFICULTY_EASY) > 3, true)
check("bot burst Hard is faster than Medium", SharedMath.GetBotBurstInterval(SharedMath.BOT_DIFFICULTY_HARD) < 3, true)
check("bot burst on rotation 3 Medium", SharedMath.IsBotBurstRotation(3, SharedMath.BOT_DIFFICULTY_MEDIUM), true)
check("bot idle on rotation 1 Medium", SharedMath.IsBotBurstRotation(1, SharedMath.BOT_DIFFICULTY_MEDIUM), false)
check("bot idle on rotation 2 Medium", SharedMath.IsBotBurstRotation(2, SharedMath.BOT_DIFFICULTY_MEDIUM), false)

-- 5. Streak window: orange drops, miss resets, closed orange cannot score GOOD
local widths0 = SharedMath.GetZoneWidthsForStreak(0)
check("streak 0 orange is full", widths0.orange, SharedMath.ZONE_WIDTH_ORANGE)
check("streak 0 red is full", widths0.red, SharedMath.ZONE_WIDTH_RED)
check("streak 0 white is full", widths0.white, SharedMath.ZONE_WIDTH_WHITE)
local widthsRedMin = SharedMath.GetZoneWidthsForStreak(SharedMath.STREAK_ORANGE_DROP + SharedMath.STREAK_RED_TIGHTEN)
check("late streak red is tightened", widthsRedMin.red, SharedMath.ZONE_WIDTH_RED_MIN)
local widthsWhiteMin =
    SharedMath.GetZoneWidthsForStreak(SharedMath.STREAK_ORANGE_DROP + SharedMath.STREAK_WHITE_TIGHTEN)
check("late streak white is tightened", widthsWhiteMin.white, SharedMath.ZONE_WIDTH_WHITE_MIN)

local widthsDrop = SharedMath.GetZoneWidthsForStreak(SharedMath.STREAK_ORANGE_DROP)
check("streak at drop threshold removes orange", widthsDrop.orange, 0)

check("white hit at streak 0", SharedMath.ScoreFromAngularDistance(0, 0), SharedMath.SCORE_PERFECT)
check(
    "red hit just outside white",
    SharedMath.ScoreFromAngularDistance((SharedMath.ZONE_WIDTH_WHITE / 2) + 1, 0),
    SharedMath.SCORE_RED
)
check(
    "orange hit just outside red",
    SharedMath.ScoreFromAngularDistance((SharedMath.ZONE_WIDTH_RED / 2) + 1, 0),
    SharedMath.SCORE_GOOD
)
check(
    "miss outside all fields",
    SharedMath.ScoreFromAngularDistance((SharedMath.ZONE_WIDTH_ORANGE / 2) + 1, 0),
    SharedMath.SCORE_MISS
)
check(
    "orange hit becomes miss after orange is dropped",
    SharedMath.ScoreFromAngularDistance((SharedMath.ZONE_WIDTH_RED / 2) + 1, SharedMath.STREAK_ORANGE_DROP),
    SharedMath.SCORE_MISS
)
check("next streak on hit", SharedMath.NextStreak(2, SharedMath.SCORE_RED), 3)
check("next streak on miss resets", SharedMath.NextStreak(4, SharedMath.SCORE_MISS), 0)
check("next streak on skip resets", SharedMath.NextStreak(4, SharedMath.SCORE_SKIP), 0)
check(
    "clamp GOOD to miss when orange is closed",
    SharedMath.ClampScoreToOpenZones(SharedMath.SCORE_GOOD, SharedMath.STREAK_ORANGE_DROP),
    SharedMath.SCORE_MISS
)
check(
    "clamp WHITE stays open",
    SharedMath.ClampScoreToOpenZones(SharedMath.SCORE_PERFECT, SharedMath.STREAK_ORANGE_DROP),
    SharedMath.SCORE_PERFECT
)

check("needle has not passed zone before the far edge", SharedMath.HasNeedlePassedZone(40, 10, 0), false)
check("needle has passed zone after the far edge", SharedMath.HasNeedlePassedZone(56, 10, 0), true)
check("wrap-around second pass is treated as passed", SharedMath.HasNeedlePassedZone(350, 0, 0), true)
check(
    "wrap-around click that shortest-arc would call perfect is a miss",
    SharedMath.ScoreFromNeedle(350, 0, 0),
    SharedMath.SCORE_MISS
)
check("first-pass perfect still scores", SharedMath.ScoreFromNeedle(0, 0, 0), SharedMath.SCORE_PERFECT)
check("first-pass orange still scores", SharedMath.ScoreFromNeedle(40, 0, 0), SharedMath.SCORE_GOOD)

if failures > 0 then
    print(string.format("\n%d check(s) failed", failures))
    os.exit(1)
else
    print("\nAll checks passed successfully")
end

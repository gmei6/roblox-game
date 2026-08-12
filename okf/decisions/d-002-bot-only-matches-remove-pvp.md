---
type: Decision
mutability: append-only
timestamp: 2026-08-11T23:38:56-04:00
tags: [matchmaking, bot-mode, invariants]
---

# d-002: Bot-only matches become the sole production mode; PvP removed for now

Multi-table/hub architecture is a known, deliberately deferred item (see
`okf/open-questions.md`, "Standalone experience, or one activity in a bigger hub?") -
`SeatManager`/`MatchManager` are module-level singletons that only support one table, one
concurrent match, per server. Rather than block shipping a playable loop on that refactor,
Gary decided to make human-vs-bot the only match mode for now, in production too, with a
player-facing difficulty picker, and to defer real PvP until multi-table work returns.

**Decision:**
- The scripted bot is promoted from a Studio-only debug convenience to the sole production
  match mode. The hard guard `assert(p2 ~= nil or RunService:IsStudio(), ...)` in
  `MatchManager.RunMatch` is removed entirely (not relaxed to a warning) - production
  servers now support bot matches unconditionally.
- Two-human PvP is deleted, not merely made unreachable: the dual-occupant branch of
  `SeatManager.CheckSeatOccupancy`, `MatchManager`'s real-second-player scoring/winner
  branches, and `ActivePlayer2` are all removed from the source. Git history is the
  recovery path if the multi-table refactor revives PvP later - leaving a permanently-nil
  second-player parameter threaded through several functions was judged worse than
  deleting and re-adding when the time comes.
- `WrestleTable.Seat_Player1` stops being a `Seat` instance entirely and becomes
  `WrestleTable.BotDummy`, a non-interactive decorative `Model` (two anchored,
  non-colliding parts) permanently occupying the old seat-1 position. Only
  `Seat_Player2` remains a real, sittable `Seat`; sitting there is now the only way to
  start a match, and it is always against the bot.
- A 3-tier difficulty picker (Easy/Medium/Hard) appears the instant the player sits in
  seat 2, defaulting to Medium (highlighted). Picking a tier only updates the pending
  selection; after a ~4.5s grace window (`SharedMath.BOT_DIFFICULTY_PICKER_WINDOW`) the
  match auto-starts with whatever is currently selected - Medium if the player never
  touches it. Medium's weight table is bit-for-bit the original single bot-mode weights,
  so a player who ignores the picker sees no behavior change from before this decision.
  Easy/Hard weight tables (`SharedMath.BOT_WEIGHTS_BY_DIFFICULTY`) are a tunable
  placeholder pending playtesting, not precision-balanced.
- `FINAL-MVP-PLAN.md` is retired to `okf/old/FINAL-MVP-PLAN.md` as a frozen, historical,
  point-in-time snapshot from the original MVP build. It is not updated to reflect this
  change. Going forward, project state and architecture updates go through the
  `edit-okf` skill into the `okf/` bundle, not that file.

**Invariants preserved unchanged**, verified by reading `MatchManager.lua`/
`SeatManager.lua` in full before this change: the `CurrentMatchToken` guard against a
dying match coroutine clobbering a newer match's state; `BOT_USER_ID = -1` staying
strictly inert (sent as `p2Id` display data only, never compared by equality anywhere,
since Roblox Studio's local-server test tool assigns real test clients negative UserIds
too); the `Seat.CanTouch=false` + `Seat.Disabled=true` combo on the one seat that remains
interactive; and `estimatedClickTime` still feeding `GetNeedleAngle` unclamped.

Consequences:
- `AGENTS.md`'s "what this project is" framing and its seat-invariant bullet ("Both
  seats must keep both properties set") needed rewording, since seat 1 is no longer a
  `Seat` at all - see the same commit for those edits.
- `okf/open-questions.md`'s "standalone vs. hub" item is where PvP's eventual return
  should be tracked and re-opened.

---
mutability: live
type: concept
---

# Status

_As of 2026-08-12._

- **Bot-only matches confirmed working live in Studio.** Sitting at
  `Seat_Player2` (the only interactive seat) always starts a match against the
  scripted bot - Gary has spawned in and played it. Difficulty is chosen via
  three world-space ground markers (`EasyMarker`/`MediumMarker`/`HardMarker`
  under `WrestleTable`, `ClickDetector`-driven, a single shared
  `NextBotDifficulty` visible to anyone in the world); pressing `E` starts the
  match immediately with whatever's selected, using `MatchManager`'s existing
  3-2-1 countdown. See `okf/decisions/d-002-bot-only-matches-remove-pvp.md` for
  the full invariant-change record. Not yet confirmed: whether Easy/Hard's
  weight tables actually feel meaningfully different over a full match (they're
  a tunable placeholder, never played through), and the full
  fault-cleanup/re-sit path.
- **Match UI reworked to match `.lavish/ui-concept.html`.** A new
  `ChalkShapes.lua` module procedurally rasterizes shapes plain Roblox `Frame`s
  can't express (curved zone arcs, a real hexagon countdown badge, a tintable
  fist silhouette) into runtime `EditableImage`s, with a graceful Frame/color-chip
  fallback if `EditableImage` isn't available client-side. Fixed a real bug along
  the way: the round-history fist icons previously used a `TextLabel` emoji
  glyph, which Roblox's color-font rendering renders regardless of `TextColor3` -
  so the color-coded round history wasn't actually rendering distinct colors
  before this fix.
- **A larger "Brutalist Hub" environment was built, then deliberately unwired.**
  A 3x3-zone building (atrium, cell blocks, cafeteria, lounge, reception) plus a
  chess table/benches and a "Cold War Asylum" decoration pass (rusted-metal
  reskin, fluorescent lighting, roof/vents, atmosphere, clutter props) were built
  out and captured into `default.project.json` + two new `ServerScriptService`
  scripts (`ChessBoardInit.server.lua`, `AsylumSetup.server.lua`). All of it was
  then removed from the active `Workspace` tree because the hub's walls blocked
  the only entrance to the arm-wrestling table, making it untestable. **Nothing
  was deleted** - the scaffold's original export lives at
  `okf/roblox-assistant-generated/roadmap.rbxmx`, both scripts remain on disk,
  just unwired from `default.project.json`. This is the next real chunk of work,
  not a dead end - see `okf/charlie/onboarding.md` §5.
- **Known no-op worth fixing eventually:** the asylum decoration script sets
  `MaterialVariant` strings (`"cinderblock_asylum"`, `"rusted_metal"`, etc.) on
  many parts, but no `MaterialVariant` has ever been registered anywhere in this
  project - that requires uploading real texture assets to Roblox by hand, not
  achievable from code alone. Those lines are currently inert; the actual look is
  flat `Material` enum + `Color`.
- **`okf/charlie/` created** - an onboarding doc (`onboarding.md`) and a visual
  companion (`welcome.html`, built via the `lavish` skill) for Charlie, a new
  collaborator working in Cursor.
- **Full toolchain re-verified green after every round of the above**: `rojo
  build`, `selene src/`, `stylua --check src/ tests/`, `lune run
  tests/SharedMath.test.lua`, `lune run tests/ChalkShapes.test.lua` - all
  independently re-run and checked against the actual built XML, not just trusted
  on a subagent's report.
- **`FINAL-MVP-PLAN.md` retired to `okf/old/FINAL-MVP-PLAN.md`**, frozen as a
  historical, no-longer-maintained snapshot of the original two-player design.
  Current architecture/status/decisions live in `okf/` via the `edit-okf` skill
  going forward.
- **Six real bugs found and fixed during the original MVP build**, all
  independently verified rather than trusted on description alone (full account
  in `okf/old/FINAL-MVP-PLAN.md` §2, frozen/historical): a Rojo filename suffix
  that would have silently broken the client script, a `UDim2`/`UDim` JSON
  serialization format error, an unscoped `SyncMatchEnd` broadcast that showed
  every player's match-end banner to every other player, a debug-bot sentinel
  `UserId` that collided with values Roblox Studio's own local-server test tool
  assigns to real test clients, a match-state race between a dying aborted-match
  coroutine and a newly-started match, and `Seat.CanTouch=false` not actually
  suppressing auto-sit-on-touch (only `Seat.Disabled=true` does - confirmed live
  in Studio, not just from docs).
- **`rojo serve` live sync is running and connected**, restarted mid-session to
  safely pick up the captured scaffold; Charlie's setup instructions are in
  `README.md`'s "Getting Started" section.
- **Official `/project-init` run (2026-08-11).** The earlier hand-merged scaffold
  repo was set aside as `~/Downloads/projects/roblox_old` (its full git history
  preserved there); this repo is a fresh official scaffold with the game code,
  docs, and the filled okf/AGENTS content merged in on top (see `decisions/d-001`).
  The scaffold's `session-start`/`session-wrapup` skills were repaired from
  `~/ai`'s `template-*` asset sources - the parked-rename defect in `~/ai` itself
  remains, deliberately untouched.

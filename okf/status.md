---
mutability: live
type: concept
---

# Status

_As of 2026-08-11._

- **MVP skeleton built and committed** (`cb9c4fb`). All 7 runtime modules plus
  manifest and tooling artifacts exist under `src/`. Full toolchain verified green:
  `rojo build` succeeds (inspected at the XML level - correct instance classes,
  correctly-serialized `UDim2` values), `selene` 0 errors/0 warnings, `stylua --check`
  clean, `lune` unit tests for the pure timing math all pass.
- **Six real bugs found and fixed during review**, all independently verified rather
  than trusted on description alone (see `FINAL-MVP-PLAN.md` §2 for the full account
  of each): a Rojo filename suffix that would have silently broken the client script,
  a `UDim2`/`UDim` JSON serialization format error, an unscoped `SyncMatchEnd`
  broadcast that showed every player's match-end banner to every other player, a
  debug-bot sentinel `UserId` that collided with values Roblox Studio's own
  local-server test tool assigns to real test clients, a match-state race between a
  dying aborted-match coroutine and a newly-started match, and `Seat.CanTouch=false`
  not actually suppressing auto-sit-on-touch (only `Seat.Disabled=true` does -
  **confirmed live in Studio**, not just from docs).
- **`rojo serve` live sync is running and connected** (verified via `lsof`: server up,
  listening on `localhost:34872`, with an established connection). README now
  documents the Rojo Studio plugin's "Connect" step, which the original scaffold
  README never mentioned.
- **Not yet playtested end-to-end.** Only the seat auto-sit-suppression behavior has
  been confirmed live in Studio. The full match loop (dial timing, click scoring,
  momentum resolution, victory/defeat/draw banners, debug bot mode) has not yet been
  played through by a human in Studio - Section 16 of `FINAL-MVP-PLAN.md` has the
  manual test protocol for this.
- **Official `/project-init` run (2026-08-11).** The earlier hand-merged scaffold repo
  was set aside as `~/Downloads/projects/roblox_old` (its full git history preserved
  there); this repo is a fresh official scaffold with the game code, docs, and the
  filled okf/AGENTS content merged in on top (see `decisions/d-001`). The scaffold's
  `session-start`/`session-wrapup` skills were repaired from `~/ai`'s `template-*`
  asset sources — the parked-rename defect in `~/ai` itself remains, deliberately
  untouched.

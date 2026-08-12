---
mutability: live
type: concept
---

# Risks

- **Client/server `GetTargetAngle` divergence.** The entire zero-trust scoring
  model assumes the client and server compute bit-identical target angles from the
  same seed. Nothing automated checks this (Lune doesn't expose Roblox's `Random`).
  If it ever silently diverges (an engine update, a platform difference), every
  hit/miss judgement is wrong and it will look like unfair scoring, not a bug.
  Mitigation: `FINAL-MVP-PLAN.md` §16 item 5's manual print-and-compare check -
  not yet run.
- **Not playtested end-to-end.** Only seat auto-sit suppression has been confirmed
  live; the actual match loop (timing, scoring, momentum, banners) has not been
  played through by a human yet. See `okf/status.md`/`okf/next-actions.md`.
- **Single-table architecture is a real constraint, not just a scope note.** If
  product direction shifts toward multiple tables/a hub before the instance-per-
  match refactor happens, expect real rework in `MatchManager`/`SeatManager`, not a
  small patch.

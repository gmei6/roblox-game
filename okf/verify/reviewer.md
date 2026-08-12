---
mutability: live
type: concept
---

# Verify — Reviewer

Design and contracts criteria for the `verify` skill's Step 1 (reviewer). The reviewer subagent
gets this file's content plus the diff/artifact under review and the spec it claims to satisfy —
nothing else.

- Design intent lives in `FINAL-MVP-PLAN.md` at the repo root, specifically its §2
  "Key Design Decisions" - treat those as binding constraints, not suggestions. Any
  change that contradicts one must state why explicitly, per that section's own
  framing.
- Contracts that matter most: the `RemoteEvent` argument signatures (`SubmitClick`,
  `SyncMatchStart`, `SyncMomentum`, `SyncMatchEnd`) must match exactly between
  `MatchManager.lua` (fires) and `DialController.client.lua` (receives) - a silent
  positional-argument mismatch has no compile-time check in Luau. Also check every
  `WaitForChild`/`require` path against `default.project.json`'s actual tree.
- Edge cases this project has been burned by before (all in `FINAL-MVP-PLAN.md` §2 -
  re-check none of these are reintroduced): clamping click timing into a rotation
  boundary (freezes the reconstructed angle at 0°); a Rojo file-suffix that silently
  changes an instance's class instead of erroring; a flat-array `UDim2`/`UDim` in the
  manifest (silently wrong, not a build failure); a sentinel value compared by
  equality against a real player's `UserId` (Roblox Studio's own test tooling can
  produce colliding values).

Until re-filled with something more specific, this file's content is what the `verify`
skill uses in place of its generic reviewer criteria.

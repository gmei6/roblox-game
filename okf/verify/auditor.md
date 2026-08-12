---
mutability: live
type: concept
---

# Verify — Auditor

Definition-of-Done checklist for the `verify` skill's Step 3 (auditor). The auditor subagent gets
this file's content plus the diff/artifact under review and the spec it claims to satisfy —
nothing else, including no view of the reviewer's or critic's findings. It always runs an
internal-consistency pass on the deliverable first, before checking anything below.

- Binary PASS/FAIL bar (see `okf/architecture/definition-of-done.md` for the full
  version), for any change to `default.project.json`, `MatchManager.lua`,
  `SeatManager.lua`, or `DialController.client.lua`:
  1. `rojo build` was actually run and succeeded (exit 0) - not just "the JSON looks
     valid."
  2. `selene src/` was actually run and reports 0 errors, 0 warnings.
  3. `stylua --check src/ tests/` was actually run and exits 0.
  4. `lune run tests/SharedMath.test.lua` was actually run and reports "All checks
     passed successfully."
  5. If the change affects runtime behavior, not just structure - was a real Studio
     test actually performed, and what specific, concrete observation did it report?
     A claim of "verified" that only ran the four checks above but touches
     seat/physics/camera/timing behavior is incomplete. (The old manual test
     protocol lived in `FINAL-MVP-PLAN.md` §16, now retired and describing a
     two-human design this project no longer builds - don't follow it as a
     checklist; `okf/next-actions.md` has the current list of what still needs a
     live pass.)
- Past traps to check were not repeated (all found and fixed once already, in this
  project's own history - see `okf/old/FINAL-MVP-PLAN.md` §2, frozen/historical,
  for the full account of each):
  a `.lua` file named with an unrecognized Rojo suffix instead of `.server.lua`/
  `.client.lua`; a flat-array `UDim2`/`UDim` in the manifest instead of the explicit
  wrapper form; a `RemoteEvent` broadcast (`FireAllClients`) with no participant
  check on the receiving client, so non-participants see UI meant for match
  participants only; a sentinel value compared by equality against a real player's
  `UserId`; module-level match state with no per-match guard against a dying
  coroutine from a prior aborted match.
- Things this project's own history shows get claimed without being run: "the build
  succeeds" (verify with a real `rojo build`, not by reading the JSON); "the lint/
  format/tests pass" (verify by actually running `selene`/`stylua`/`lune` - they were
  pinned in `rokit.toml` for two fix rounds before anyone actually ran them);
  "verified in Studio" (this can only be true if a human actually ran Studio and
  reported a concrete observation - there is no way to run Roblox Studio headlessly,
  so any such claim from an agent alone should be treated as unverified until a
  human confirms it).

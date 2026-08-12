---
mutability: live
type: concept
---

# Verify — Critic

Adversarial-testing criteria for the `verify` skill's Step 2 (critic). The critic subagent gets
this file's content plus the diff/artifact under review and the spec it claims to satisfy —
nothing else, including no view of the reviewer's findings.

- Timing boundaries: clicks arriving right at a rotation's start/end edge, both
  slightly before and slightly after. This is the exact class of input that broke
  two earlier design attempts (see `FINAL-MVP-PLAN.md` §2) - any change to
  `GetNeedleAngle`/`EvaluateClickScore`/the `rotStartTime`/`rotEndTime` windowing in
  `SubmitClick.OnServerEvent` needs this checked specifically.
- Malformed/out-of-range `rotationId` from the client (non-number, non-integer,
  negative, far in the future) - `SubmitClick.OnServerEvent` is the only place a
  client sends anything, and it is the sole trust boundary in this project.
- Packet spam: rapid repeated `SubmitClick:FireServer` calls for the same and for
  different `rotationId`s within one rotation window.
- Concurrency: a match ending (normally or via fault-abort) at nearly the same
  moment a new match starts on the same table - this is exactly the race
  `CurrentMatchToken` in `MatchManager.lua` exists to prevent; any change to match
  lifecycle should be checked against this specifically, not just against the
  happy path.
- Cross-validation: `SharedMath.GetTargetAngle(seed, rotationId)` must return
  identical results when called from server (`MatchManager.lua`) and client
  (`DialController.client.lua`) given the same seed and rotation - this is the
  single load-bearing shared-implementation assumption in the whole design (see
  `FINAL-MVP-PLAN.md` §16 item 5) and cannot be checked by the Lune test suite,
  since Lune does not expose Roblox's `Random` datatype.
- Domain-specific: any sentinel/placeholder value (like the debug bot's `UserId`)
  checked by equality anywhere - ask whether a real player (including a Roblox
  Studio local-server test client, which gets negative UserIds) could ever produce
  that exact value.

Until re-filled with something more specific, this file's content is what the
`verify` skill uses in place of its generic critic criteria.

---
mutability: live
type: concept
---

# Verify — Critic

Adversarial-testing criteria for the `verify` skill's Step 2 (critic). The critic subagent gets
this file's content plus the diff/artifact under review and the spec it claims to satisfy —
nothing else, including no view of the reviewer's findings.

- TODO(scaffold): What inputs or conditions has this project's code broken on before (boundary
  values, malformed input, concurrency, resource limits)?
- TODO(scaffold): Does this project have more than one implementation of the same logic that
  should agree (e.g. two languages, a reference vs. an optimized path)? If so, name the
  cross-validation check here.
- TODO(scaffold): Are there specific adversarial angles unique to this project's domain that a
  generic critic wouldn't think to try?

Until filled in, the `verify` skill uses its own generic critic criteria (adversarial inputs,
boundary conditions, error paths) instead of this file.

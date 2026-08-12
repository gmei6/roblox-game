---
mutability: live
type: concept
---

# Verify — Auditor

Definition-of-Done checklist for the `verify` skill's Step 3 (auditor). The auditor subagent gets
this file's content plus the diff/artifact under review and the spec it claims to satisfy —
nothing else, including no view of the reviewer's or critic's findings. It always runs an
internal-consistency pass on the deliverable first, before checking anything below.

- TODO(scaffold): What must be true, checked against artifacts on disk, for a change to count as
  done in this project? (e.g. tests exist and pass, docs updated, specific files present.) List
  the checklist items here — this becomes the binary PASS/FAIL bar.
- TODO(scaffold): What past mistakes or traps (a lessons-learned doc, a known failure mode) should
  the auditor always check were not repeated?
- TODO(scaffold): Anything this project claims often but sometimes fabricates or skips (e.g. "ran
  the tests," "checked in CI") that the auditor should verify from disk rather than take on faith?

Until filled in, the `verify` skill uses its own generic auditor criteria (Definition-of-Done
evidence from disk, laziness/fabrication checks) instead of this file.

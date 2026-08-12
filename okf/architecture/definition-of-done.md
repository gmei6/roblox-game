---
mutability: live
type: concept
---

# Definition of Done

For any change touching `default.project.json`, `MatchManager.lua`, `SeatManager.lua`,
or `DialController.client.lua`:

1. `rojo build -o /tmp/<name>.rbxlx` succeeds (exit 0).
2. `selene src/` reports 0 errors, 0 warnings.
3. `stylua --check src/ tests/` exits 0 (or `stylua src/ tests/` was run to apply
   formatting first).
4. `lune run tests/SharedMath.test.lua` reports "All checks passed successfully".
5. If the change affects runtime *behavior* (physics, seat/touch, camera, UI timing,
   anything not purely structural) - the relevant item(s) in `FINAL-MVP-PLAN.md` §16's
   manual Studio test protocol have actually been run by a human, not assumed. State
   explicitly which items were and weren't covered; do not report a behavioral change
   as verified on the strength of the build/lint/test cycle alone.

See `okf/verify/auditor.md` for the full checklist the `verify` skill's gate uses,
which restates this plus project-history-specific traps to check were not repeated.

---
mutability: live
type: concept
---

# Benchmark

- **Toolchain gate (automated; all four must be clean before any change is "done"):**
  `rojo build` exit 0; `selene src/` 0 errors / 0 warnings; `stylua --check src/ tests/`
  clean; `lune run tests/SharedMath.test.lua` all checks pass (the `Random`-datatype
  determinism check SKIPs under Lune by design — it can only run in Studio).
- **MVP success:** a full two-player match plays end-to-end in Studio with fair scoring —
  every item of `FINAL-MVP-PLAN.md` §16's manual protocol confirmed live, including the
  single most load-bearing check: client and server `GetTargetAngle` agree bit-identically
  for the same seed and rotation (item 5). As of 2026-08-11 only item 6 (seat auto-sit
  suppression) has been confirmed live.
- **Fairness invariants hold under stress:** boundary-timing clicks score against the
  actual needle position (never frozen at 0°), packet spam is dropped after the first
  click per rotation, and no player outside a match ever sees its UI. Regressions here
  present as "unfair scoring", not crashes — the Lune boundary test plus §16 items 1-2
  are the measures.

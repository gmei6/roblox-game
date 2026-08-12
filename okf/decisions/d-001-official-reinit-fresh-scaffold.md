---
type: Decision
mutability: append-only
timestamp: 2026-08-11T00:00:00-07:00
tags: [scaffolding, repo-layout]
---

# d-001: Official re-init as a fresh scaffold, merging the game in (history preserved in roblox_old)

`work-so-far-roblox.md` flagged an unmade decision: the previous repo carried a *hand-merged*
`/project-init` scaffold (commit `9a58ee9`), because the official `scaffold_project.sh` refuses
non-empty targets. Options were (a) official run into a new empty directory, then merge the
game in; (b) strip the hand-merged scaffold files out first and re-run in place; (c) something
else.

**Decision: option (a).** Gary renamed the old repo to `~/Downloads/projects/roblox_old`
(clearing the `roblox` path), and this session ran the official scaffold there, then merged in
the game code (`src/`, `tests/`, manifest, tool configs), the docs (`FINAL-MVP-PLAN.md`,
`work-so-far-roblox.md`, `README.md`), and the already-filled okf/AGENTS content from
`roblox_old`.

Consequences:
- This repo's git history starts at the official scaffold commit. The original 4-commit
  history (initial Rojo scaffold → MVP build with 6 bug fixes → hand-merged scaffold →
  handoff doc) is preserved intact in `roblox_old`, which is kept, not deleted.
- The scaffold's `session-start`/`session-wrapup` skills were copied in empty (an upstream,
  intentionally-parked rename in `~/ai`'s project-init assets) and were repaired here from the
  `template-session-start`/`template-session-wrapup` sources. The upstream defect in `~/ai`
  was left untouched, per standing instruction.

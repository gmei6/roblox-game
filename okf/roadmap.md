---
mutability: live
type: concept
---

# Roadmap

All optional and non-blocking; sourced from `FINAL-MVP-PLAN.md` §17 and
`okf/open-questions.md`. Nothing here starts before the §16 Studio verification protocol
is complete.

- Camera shake on big momentum swings (impact feedback on a `SCORE_MISS`).
- Distinct sound effects per hit tier — Miss/Good/Perfect currently share one click sound.
- Multi-phase sudden death / dynamic zone decay — explicitly rejected for MVP; revisit
  only with a recorded reason (the static 60°/20° zones plus the 25-rotation cap already
  guarantee resolution).
- Multi-table / hub refactor (instance-per-match instead of the current module-level
  singletons) — blocked on the "standalone vs hub" identity decision.
- Matchmaking/queueing feedback for a 3rd+ player at an occupied table.
- Progression/persistence (DataStore, leaderboard, rewards) — decide before building more
  UI around the current win/loss banner, since it will reshape the match-concluded flow.
- Real animated arm rig instead of the single tilting block (materially more scope:
  welds/animation).

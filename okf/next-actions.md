---
mutability: live
type: concept
---

# Next Actions

- **Playtest the difficulty tiers properly.** Bot-only mode (ground-marker
  difficulty picker, immediate 3-2-1 countdown on sit) is confirmed working live
  in Studio - Gary has spawned in and tested it. Not yet confirmed: that Easy
  actually feels easier and Hard actually feels harder over a full match (the
  weight tables in `SharedMath.lua` are a tunable placeholder, never played
  through), and the full fault-cleanup path (disconnect/die/reset mid-match,
  then immediately re-sit and pick again).
- **Fix the Brutalist Hub's access problem, then pick the design back up.** A
  larger environment was built out this session and deliberately unwired from
  `default.project.json` because its walls blocked the only entrance to the
  arm-wrestling table. Nothing was lost - see
  `okf/charlie/onboarding.md` §5 for exactly what exists and where. This is
  explicitly the next real chunk of work, not a dead end.
- **Decide project direction/scope before broadening architecture further:**
  single table vs. multi-table/hub, matchmaking queue, persistence/rewards - all
  still deliberately deferred (see `okf/open-questions.md`). The Brutalist Hub
  work makes "one activity in a bigger hub" a live possibility now, not just a
  hypothetical - worth actually deciding rather than leaving open much longer.
- **Historical protocol note:** the old manual test protocol lived in
  `FINAL-MVP-PLAN.md` §16, which described the two-human PvP build. That file is
  now retired to `okf/old/FINAL-MVP-PLAN.md` as a frozen historical snapshot and
  doesn't reflect the current bot-only design - don't follow it as a checklist.
  `okf/verify/auditor.md` has the current Definition-of-Done bar instead.

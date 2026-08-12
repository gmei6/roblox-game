---
mutability: live
type: concept
---

# Open Questions

- **Standalone experience, or one activity in a bigger hub?** The current
  architecture (`SeatManager`/`MatchManager` as module-level singletons) only
  supports one table, one concurrent match, per server. Fine if this is the whole
  experience; needs an instance-per-match refactor if more tables/activities are
  planned. Not yet decided - see `okf/identity.md`'s "is not" list.
- **Matchmaking/queueing:** with exactly 2 fixed seats and no queue, a 3rd player
  who wants in just sees a disabled `ProximityPrompt` with no other feedback.
  Deliberately out of MVP scope; revisit if it feels bad in practice.
- **Progression/persistence:** no `DataStore`, leaderboard, currency, or badges
  anywhere. Deliberately deferred - retrofitting persistence later will likely
  reshape the "match concluded" event flow, so decide before building much more UI
  around the current win/loss banner.
- **Visual fidelity of the "arm":** currently a single unstyled tilting block, not
  animated character arms. Fine for MVP; a real rig would be materially more scope
  (welds/animation), not a small follow-up.

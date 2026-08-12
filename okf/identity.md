---
mutability: live
type: concept
---

# Identity

- **Is:** a single, self-contained Roblox mini-game (Rojo/Luau), built around one
  arm-wrestling table with a server-authoritative timing dial. See
  `FINAL-MVP-PLAN.md` for the full architecture and design decisions.
- **Is not (yet, deliberately out of MVP scope):** a hub/lobby with multiple
  concurrent tables (the current architecture is a single-table singleton by
  design - see `MatchManager`/`SeatManager`); a game with persistence, rewards,
  currency, or a leaderboard; matchmaking/queueing for a 3rd+ waiting player;
  rigged/animated character arms (the "arm" is an abstract tilting block); or any
  spectator-facing UX beyond the arm tilting and a click sound.

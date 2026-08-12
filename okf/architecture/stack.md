---
mutability: live
type: concept
---

# Stack

- **Engine:** Roblox, synced via [Rojo](https://rojo.space) 7.7.0 - Luau source files
  on disk map to a DataModel tree declared in `default.project.json`.
- **Language:** Luau (typed Lua dialect).
- **Toolchain manager:** [Rokit](https://github.com/rojo-rbx/rokit), pinned in
  `rokit.toml` - `rojo`, `selene` (lint), `stylua` (format), `lune` (headless Luau
  runtime for unit tests).
- **Networking:** Roblox `RemoteEvent`s under `ReplicatedStorage.Remotes`, all
  server-authoritative (see `FINAL-MVP-PLAN.md` §2's zero-trust design decision).
- **Testing:** `lune run tests/SharedMath.test.lua` for pure timing math (headless,
  no Studio needed); a manual protocol in `FINAL-MVP-PLAN.md` §16 for anything that
  needs a live Studio session (physics, seat behavior, network timing under
  emulated latency).

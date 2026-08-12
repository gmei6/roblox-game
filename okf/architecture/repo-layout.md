---
mutability: live
type: concept
---

# Repo Layout

```
default.project.json     Rojo manifest - the DataModel tree, incl. WrestleTable/GUI/Remotes
rokit.toml                Pinned toolchain versions
selene.toml, stylua.toml  Lint/format config
FINAL-MVP-PLAN.md         Full architecture, design decisions, verification protocol
src/
  ReplicatedStorage/       Shared modules (SharedMath, WrestleVisuals) - client + server
  ServerScriptService/     Server-authoritative modules (MatchManager, SeatManager, ServerInit)
  StarterGui/               Client UI/input (DialController.client.lua)
tests/
  SharedMath.test.lua       Lune unit tests for the pure timing math
okf/                       This knowledge bundle
.agents/skills/, .claude/  Agent tooling (edit-okf, session-start/wrapup, no-mistakes, skill-creator)
```

`FINAL-MVP-PLAN.md` is the canonical reference for *why* the tree looks like this -
its Section 3 implementation order and Section 2 design decisions should stay in
sync with any structural change made here.

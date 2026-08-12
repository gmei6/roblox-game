# Arm Wrestling Mini-Game

A timing-based, server-authoritative arm wrestling mini-game for Roblox: a player
races a rotating dial against a scripted bot opponent. Current architecture, status,
and decisions live in `okf/` (start at `okf/index.md`). `FINAL-MVP-PLAN.md`, the
original two-player design plan, is retired and frozen at
[`okf/old/FINAL-MVP-PLAN.md`](okf/old/FINAL-MVP-PLAN.md) - useful for historical
netcode rationale, but no longer maintained and doesn't reflect the current design.

New to this repo? See [`okf/charlie/onboarding.md`](okf/charlie/onboarding.md) (and
its visual companion, `okf/charlie/welcome.html`) for a full walkthrough.

## Toolchain

This project pins its toolchain (`rojo`, `selene`, `stylua`, `lune`) via
[Rokit](https://github.com/rojo-rbx/rokit). Install Rokit itself first:

```bash
curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
```

Then, from the repo root:

```bash
rokit install   # first run will prompt to trust each tool
```

## Getting Started

Build the place from scratch:

```bash
rojo build -o "roblox.rbxlx"
```

Open `roblox.rbxlx` in Roblox Studio, then start the Rojo server:

```bash
rojo serve
```

**Live sync requires one more step Rojo's CLI can't do for you:** install the
[Rojo Studio plugin](https://rojo.space/docs/v7/getting-started/installation/#installing-the-roblox-studio-plugin)
(`rojo plugin install` or from the Roblox creator marketplace), then click **Connect**
in the plugin's toolbar panel inside Studio, once, after `rojo serve` is running. A
server running with no client connected - or a Studio session that was never
connected in the first place - will silently show no live updates; there's no error
either side. If Studio isn't reflecting file changes, check the plugin panel for a
"Connect" button before assuming the server or the sync itself is broken.

## Checks

```bash
selene src/                              # lint
stylua --check src/ tests/               # format check (drop --check to apply)
lune run tests/SharedMath.test.lua       # pure-math unit tests
lune run tests/ChalkShapes.test.lua      # procedural-shape rasterizer unit tests
```

For more help, check out [the Rojo documentation](https://rojo.space/docs).
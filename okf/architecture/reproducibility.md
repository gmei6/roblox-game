---
mutability: live
type: concept
---

# Reproducibility

```bash
rokit install                                # installs rojo/selene/stylua/lune pinned in rokit.toml
                                              # (first run prompts to trust each tool)
rojo build -o "roblox.rbxlx"                 # build the place file
rojo serve                                   # then, in Studio: install + Connect the Rojo plugin
selene src/                                  # lint
stylua --check src/ tests/                   # format check
lune run tests/SharedMath.test.lua           # unit tests
```

All four checks (build, lint, format, test) are meant to be run together, not
individually - see `okf/architecture/definition-of-done.md`. Toolchain versions are
pinned exactly in `rokit.toml`; `rokit install` reproduces the same versions on any
machine.

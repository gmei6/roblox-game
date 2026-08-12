# roblox - Agent Instructions & Constitution

> **Single source of truth for every AI agent on this repo** (Claude Code, Antigravity/Gemini, …).
> Tool-specific files only *add* mechanisms; they never restate or weaken what is here.
>
> - **Antigravity** loads this file natively. **Claude Code** reads `CLAUDE.md`, which is a symlink
>   to this file, so it is picked up automatically.
> - **Keep this file under 12,000 characters** - Antigravity silently truncates rules files above that.
> - `§`-style references point into the `okf/` knowledge bundle (start at `okf/index.md`; navigate via
>   the `session-start` / `edit-okf` skills). The bundle is **not** auto-loaded - paste only the
>   task-scoped excerpt you need.

## General Guidelines

- Never use the em dash "—". Use a plain dash "-" instead.
- Begin every message with "Gary - ".
- When writing commit messages, never auto-add the agent as a co-author.
- When writing or substantially editing long Markdown files, put each full sentence on its own line.
- When making technical decisions, do not give much weight to development cost. Prefer quality,
  simplicity, robustness, scalability, and long-term maintainability.
- When fixing bugs, first reproduce the bug end-to-end as a user would experience it, so the fix
  addresses the real problem.
- Hold a high bar on engineering excellence: fix lint, test failures, and flakiness you encounter,
  even when not strictly in scope.

## Project Constitution

- **What this project is:** A timing-based, server-authoritative arm wrestling mini-game for
  Roblox, built with Rojo/Luau. Two players sit at a table, race a rotating dial against a
  shared-seed target zone, and the server resolves click timing into momentum that decides the
  match. Full architecture, design decisions, and rationale live in `FINAL-MVP-PLAN.md` at the
  repo root - read it before making any change to the netcode, timing math, or DataModel
  structure.
- **Non-negotiable invariants** (see `FINAL-MVP-PLAN.md` §2 for the full reasoning behind each):
  - The server never trusts a client-reported angle or hit result - it only accepts a
    `rotationId` and independently reconstructs target angle, needle angle, and score.
  - `estimatedClickTime` is fed into `GetNeedleAngle` unclamped, on the continuous timeline.
    Clamping into a rotation's `[rotStartTime, rotEndTime]` window was tried twice and rejected
    both times - it freezes the reconstructed angle at 0° for clicks near a rotation boundary.
    Do not reintroduce a clamp here.
  - No sentinel value (a "reserved" number standing in for a special case) may ever be compared
    by equality against a real player's `UserId`. Roblox Studio's local-server test tool assigns
    real test clients negative UserIds (`-1`, `-2`, ...), so this is not hypothetical - it broke
    the debug bot-mode feature during initial development. Any such distinction (e.g. "is this
    the bot") must be carried as its own explicit flag over the wire, never encoded into a shared
    numeric field.
  - `Seat.CanTouch = false` does not suppress Roblox's built-in auto-sit-on-touch; only
    `Seat.Disabled = true` does (confirmed live in Studio). Both seats must keep both properties
    set. Seating only ever happens through the `ProximityPrompt -> Seat:Sit()` path.
  - `MatchManager`'s module-level match state is guarded by a per-match token
    (`CurrentMatchToken`) specifically because a fault-aborted match's coroutine can still be
    unwinding in the background when a new match starts on the same table. Any future change to
    match lifecycle must preserve this guard or replace it with an equivalent one - do not let a
    dying coroutine's tail touch state or fire a network event after a newer match has started.
- **Persona & roles:** Act as the implementer and first-line reviewer for this codebase. Verify
  claims against a real `rojo build` / `selene` / `stylua --check` / `lune run` cycle, not by
  reading source or JSON and assuming it is correct - this project's own history has multiple
  concrete bugs (a Rojo filename suffix, a `UDim2` serialization format) that were invisible to
  static reading and only surfaced by actually running the toolchain.
- **Operational guardrails:**
  - Any change to `default.project.json`, `MatchManager.lua`, `SeatManager.lua`, or
    `DialController.client.lua` must be verified with `rojo build`, `selene src/`,
    `stylua --check src/ tests/`, and `lune run tests/SharedMath.test.lua` before being
    considered done. All four must be clean (`rojo build` exit 0; `selene` 0 errors/0 warnings;
    `stylua --check` exit 0; `lune` "All checks passed").
  - Anything that changes runtime *behavior* rather than just data-model structure (physics,
    seat/touch behavior, camera, UI timing) cannot be fully verified by the toolchain above - it
    needs a live Studio check. Say so explicitly rather than reporting it as verified.
  - Toolchain versions are pinned in `rokit.toml`; do not loosen or bump a pin without a reason
    recorded in `okf/decisions/`.
- **Definition of Done:** See `okf/verify/auditor.md` for the concrete checklist consumed by the
  `verify` skill's gate.

## Memory (OKF bundle)

- Begin each session with the `session-start` skill; end with `session-wrapup`.
- The `okf/` bundle is the durable memory. Respect every `mutability: frozen` file (change only via
  an `okf/decisions/` entry) and never edit append-only files by hand - use the `edit-okf` skill's
  `append_okf.py` script.

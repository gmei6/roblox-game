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

## Project Constitution (fill this in)

> TODO(scaffold): replace the stubs below with this project's actual invariants. Until then they
> are placeholders.

- **What this project is:** _one-paragraph description of roblox._
- **Non-negotiable invariants:** _the scientific/structural/product rules that must always hold._
- **Persona & roles:** _how the agent should behave (e.g. orchestrator, reviewer)._
- **Operational guardrails:** _"propose don't write", protected files, permission policy
  (always-ask / always-deny), baseline isolation via git worktrees for risky changes._
- **Definition of Done:** _what must be true before any task is marked complete._

## Memory (OKF bundle)

- Begin each session with the `session-start` skill; end with `session-wrapup`.
- The `okf/` bundle is the durable memory. Respect every `mutability: frozen` file (change only via
  an `okf/decisions/` entry) and never edit append-only files by hand - use the `edit-okf` skill's
  `append_okf.py` script.

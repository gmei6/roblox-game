---
mutability: live
type: concept
---

# Agy Workspace Conventions

This folder is the durable record of work done *outside* Claude Code sessions - manual
design work, and future work driven by Antigravity while it runs unattended or in
parallel.
It exists so that work stays reviewable later by Gary and readable back by Claude in a
future session, the same way the rest of the `okf/` bundle works.

## Containment rule

Everything this kind of work produces - design notes, scratch files, exports, session
write-ups - lives under `okf/agy/`.
Nothing from this workflow gets created elsewhere in the repo.
If design work here eventually turns into a real code change merged into `src/`, that
change gets its own normal entry in `okf/changes/` (and `okf/decisions/` if it touches a
frozen invariant) at merge time, following the root bundle's existing rules.
The `agy/` log tracks the exploratory work itself, not a duplicate of the final merge.

## Structure

- `index.md` - entry point, lists this file, the log, and every session entry.
- `conventions.md` - this file.
- `log.md` - append-only changelog, date-headed, one line per session entry. Mirrors the
  root `okf/log.md` pairing rule: every new entry file gets one line added here.
- `a-NNN-short-slug.md` - one file per work session, sequential, never renumbered.
  Mirrors `okf/changes/s-NNN-*.md`, with its own `a-` prefix so numbering never collides
  with root-level session changes.

## Entry frontmatter

```markdown
---
type: Agy Session
mutability: append-only
timestamp: <ISO 8601>
tags: [optional]
---
```

## Entry content

Each `a-NNN` entry should cover, in plain prose:

- **What was done** - the concrete work, decisions made, artifacts produced.
- **Why it was done** - the goal or problem that prompted it.
- **Outcome / artifacts** - what exists now as a result, and where it lives (inside
  `okf/agy/` per the containment rule above).
- **Open threads** - anything unresolved, to pick up next time or hand to Claude.

## Append-only discipline

Never edit a past entry once written.
If something in an earlier entry turns out wrong or needs correcting, write a new entry
that says so and link back to the one it corrects - the same rule `okf/decisions/`
already follows.
Log entries themselves also chmod to read-only on disk after being written, so an editor
can't silently rewrite history even by accident.

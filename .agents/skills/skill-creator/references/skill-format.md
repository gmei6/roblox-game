# Claude Code Skill Anatomy Reference

## Directory structure

```
skill-name/
├── SKILL.md (required)
│   ├── YAML frontmatter (name, description required)
│   └── Markdown instructions
└── Bundled Resources (optional)
    ├── scripts/    - Executable code for deterministic/repetitive tasks
    ├── references/ - Docs loaded into context as needed
    └── assets/     - Files used in output (templates, icons, fonts)
```

There are **two** layouts on this machine. Both keep the real files outside the
path Claude Code scans and use a symlink to expose them, but the paths and the
symlink style differ. Pick by where the skill lives, not by habit.

**A. Project-scoped skill** (inside a project repo):

```
<project>/.agents/skills/<name>/          # real files
<project>/.claude/skills/<name>           # RELATIVE symlink -> ../../.agents/skills/<name>
```

The relative symlink is deliberate: it survives the repo being cloned or moved.

**B. `~/ai`-scoped skill** (a global command available in every project):

```
~/ai/skills/<name>/                          # real files
~/.claude-shared/skills/<name>               # ABSOLUTE symlink -> /Users/<you>/ai/skills/<name>
```

**The per-skill link goes in the shared store, not in `~/.claude/skills`.** Since
s-014 the vendor skill dirs are themselves directory-level symlinks into that store:

```
~/.claude/skills        -> ~/.claude-shared/skills
~/.claude_rian/skills   -> ~/.claude-shared/skills
```

so one link in the store serves both accounts. Writing to `~/.claude/skills/<name>`
still appears to work — it resolves through the directory symlink — but it hides the
sharing and does not match what `policy/check-links.sh` verifies.

Absolute here, because the target is a fixed location outside any repo. This is how
`agy`, `ai-session-start`, `ai-wrapup`, `caveman`, `lavish`, `no-mistakes`,
`project-init`, and `skill-creator` are wired — eight as of 2026-07-31.

`no-mistakes` additionally has `~/.agents/skills/no-mistakes -> ~/ai/skills/no-mistakes`
for the `.agents` toolchain. It is the only skill linked into three places.

> **Corrected 2026-07-31.** This section previously documented the single-hop
> pre-s-014 path `~/.claude/skills/<name>`. It was stale for roughly a week and cost
> real time twice: `wire_skill.sh` grepped for the old pattern, matched nothing, and
> aborted under `set -o pipefail` before its own `die` could explain why (fixed in
> `347455c`); and the `overnight` skill specification was written against the wrong
> path and had to be corrected. Layout A below was checked at the same time and is
> **accurate** — `project-init/scripts/scaffold_project.sh:63` creates exactly that
> relative link.

The one exception is `~/ai`'s own `edit-okf`: it is linked from
`~/ai/.claude/skills/edit-okf` with a **relative** symlink so it applies only when
working under `~/ai`. `policy/check-links.sh` special-cases it for that reason.

Whichever layout applies: create the directory and the symlink in lockstep, never
one without the other. For layout B, also add a `check` line to
`~/ai/policy/check-links.sh` — this is the step that gets forgotten, and a skill
missing from that file is a link rot failure nobody notices.

## Frontmatter requirements

- `name` — required, lowercase kebab-case, must match the skill's directory name.
- `description` — required, a single sentence written in the third person
  that states **when to trigger** the skill, not just what it does. Claude
  Code decides whether to load a skill largely from this line alone, before
  ever reading the body — so include concrete trigger phrases/example user
  requests, not just a summary of functionality.

## Body conventions

- Start with a top-level heading: `# <Skill Name> Skill Instructions`.
- Follow with one short paragraph stating when/why to invoke this skill's logic.
- Then a `## Steps` section: a numbered, imperative list of concrete actions.
- Keep the body **short**. SKILL.md is loaded into context whenever the
  skill triggers, so push any detail that isn't needed every time into
  `references/` (loaded on demand) instead of bloating SKILL.md. This is
  "progressive disclosure."

## Bundled resources — when to use each

- `scripts/` — executable code for deterministic, repeatable tasks (e.g.
  filesystem setup, validation) that the model should shell out to rather
  than re-derive by hand each time.
- `references/` — reference docs and specs loaded into context only when
  the skill actually needs them.
- `assets/` — non-instructional files consumed in the *output* of a task
  (templates, icons, fonts, boilerplate copied into a deliverable).
- All three are optional. Do not create empty/unused subfolders — only
  create the ones a skill genuinely needs.

## Example: `read_knowledge` (style template)

```
---
name: read_knowledge
description: Allows the agent to scan and query the OKF knowledge bundle for relevant concepts.
---

# read_knowledge Skill Instructions

Use this skill's logic when starting a task to traverse `knowledge/index.md` and read matched concepts.

## Steps
1. Perform a directory scan of `knowledge/`.
2. Grep files in `knowledge/` for matching keyword indexes.
3. Incorporate past lessons directly into thinking buffers.
```

What makes this a good example to imitate:
- The `description` states the trigger condition ("when starting a task"),
  not just the mechanism.
- Each step is a short, concrete, imperative action — no filler.
- There is no unnecessary bundled-resource folder; it's a plain SKILL.md.

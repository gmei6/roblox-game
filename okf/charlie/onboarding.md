---
mutability: live
type: concept
---

# Onboarding: Charlie

## Purpose

This briefs Charlie for his first session on this repo. If you're an AI agent
reading this on his behalf, summarize it for him in your own words rather than
reading it back verbatim - he's working in Cursor, not this tool, so treat this as
background to draw on in conversation.

## 1. Installing and working with Rojo + Cursor

This project pins its toolchain (`rojo`, `selene`, `stylua`, `lune`) via
[Rokit](https://github.com/rojo-rbx/rokit), a version manager for Roblox dev tools.

1. Install Rokit:
   ```sh
   curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
   ```
2. From the repo root: `rokit install` - this reads `rokit.toml` and installs the
   exact pinned versions (first run prompts to trust each tool).
3. Everything after that - building the place file, starting `rojo serve`,
   installing the Rojo Studio plugin, and the one-time "Connect" click in the
   plugin's toolbar - is in `README.md`'s "Getting Started" section. Follow that
   directly rather than a second copy of the same steps here. Pay attention to its
   warning about silent non-sync: a `rojo serve` running with no Studio plugin
   connected shows no error on either side, it just silently doesn't update.
4. In Cursor specifically: open this repo's folder directly (not a parent folder),
   install the Rojo extension from Cursor's extension marketplace (search "Rojo" -
   Cursor is a VS Code fork and supports the same extension ecosystom), and use
   Cursor's integrated terminal to run `rojo serve`/`selene`/`stylua`/`lune`
   exactly as documented. *(Not independently verified yet - confirm the exact
   extension name once you have Cursor open, and let Gary know if anything here
   doesn't match what you actually see.)*

## 2. How Rojo works, and why we build this way

The source of truth for this project is `default.project.json` plus the `.lua`
files under `src/` - not the Roblox place file (`.rbxl`/`.rbxlx`), and not
whatever currently exists live inside an open Studio session. Text files are
diffable, reviewable, and trackable in git; a Studio session's live DataModel is
none of those things - it's just in-memory state until something exports it.

**Why we don't hand-edit in Studio:** anything changed only inside Studio is
invisible to git, and it will be **silently overwritten** the next time Rojo
syncs from disk to Studio - because from Rojo's perspective, the tracked files are
authoritative and Studio should match them. This is not hypothetical: a large
3x3-zone hub layout ("Brutalist Hub") was built directly in Studio (maybe 10
minutes of AI-generation work, not hours - but the risk is the same either way)
earlier this session and came within one `rojo serve` restart of being
permanently lost, because it only existed live in Studio and nowhere in the
tracked project. It was recovered in time, but only because that risk was caught
and the scaffold was exported and captured into `default.project.json` first, see
`okf/decisions/d-002-bot-only-matches-remove-pvp.md` and the rest of `okf/` for
how that played out.

**The one sanctioned exception - Roblox Studio's built-in Assistant feature:**
Assistant can be genuinely useful for quick generative prototyping directly in
Studio (it's what built the Brutalist Hub scaffold above). If you use it:

1. As soon as you have something worth keeping, right-click the instance(s) in
   Studio's Explorer -> **Save to File...** -> choose **Roblox XML Model File
   (`.rbxmx`)**, not the binary `.rbxm`.
2. Save it into `okf/roblox-assistant-generated/` at the repo root. That folder is
   the holding pen for "exists live in Studio, exported, not yet captured into the
   real project" - XML is human- and agent-readable, so anything in there can
   later be converted into proper `default.project.json`/`src/` entries, the same
   treatment every other hand-built object in this project has already gotten.
3. Until it's converted, treat it as *not yet real* - don't build further on top
   of Studio-only content, since it's still one resync away from disappearing.

**Do not confuse this with `okf/agy/`** - that's a completely different thing:
session logs from Antigravity, a separate AI CLI tool Gary also uses for design
work, following its own append-only conventions (see `okf/agy/conventions.md`).
`okf/roblox-assistant-generated/` is specifically for raw exports out of Roblox
Studio's own Assistant feature.

## 3. Housekeeping facts before you touch anything

- **Nothing in this repo is committed yet beyond the original scaffold.**
  `git log` currently shows exactly two commits - the official `project-init` scaffold
  and the initial MVP merge. Everything since (bot-only match mode, the full GUI
  rework, the Brutalist Hub work, all of it) is sitting **uncommitted** in the
  working tree right now. Check `git status` before doing anything that could
  discard uncommitted work (`git checkout`/`reset`/`clean`, etc.) - there is a lot
  to lose.
- **The verification bar is non-negotiable.** Any change to `default.project.json`,
  `MatchManager.lua`, `SeatManager.lua`, or `DialController.client.lua` must pass
  all four, before it's considered done: `rojo build` (exit 0), `selene src/` (0
  errors/0 warnings), `stylua --check src/ tests/` (clean), `lune run
  tests/*.test.lua` (all pass). `AGENTS.md` at the repo root has the full rule and
  the project's other non-negotiable invariants - read it first, it's short.

## 4. What to work on right now

See `okf/next-actions.md` - kept current, don't duplicate it here.

## 5. The unwired Brutalist Hub - yours to pick up and improve

A larger environment around the arm-wrestling table ("Brutalist Hub": a 3x3-zone
building with an atrium, cell blocks, cafeteria, lounge, etc., plus a "Cold War
Asylum" decoration pass - rusted metal, fluorescent lighting, atmosphere/fog, clutter
props) was built out this session, then **deliberately removed from the active
`Workspace` tree** because its walls blocked the only entrance to the center room,
which made the arm-wrestling table itself untestable. Nothing was deleted:

- The scaffold's full structure is captured in `default.project.json` history and
  its original export sits at `okf/roblox-assistant-generated/roadmap.rbxmx`.
- The decoration script is `src/ServerScriptService/AsylumSetup.server.lua` and the
  chess-table/checkerboard script is `src/ServerScriptService/ChessBoardInit.server.lua`
  - both still exist, just not wired into `default.project.json` right now.
- Known issue worth knowing before you dive in: the decoration script sets a
  `MaterialVariant` string (e.g. `"cinderblock_asylum"`, `"rusted_metal"`) on many
  parts, but no `MaterialVariant` has ever actually been registered anywhere in
  this project (that requires uploading real texture assets to Roblox, which no
  agent could do from this codebase) - so those lines are currently inert no-ops,
  and everything renders as flat `Material` enum + `Color` instead of the textured
  look the names imply.

**This is explicitly yours to pick up.** Fix the access problem (the center room
needs a real entrance before the hub can coexist with a testable arm-wrestling
table), then carry the design further - see the "Potential directions" section
below for where that could go, and the resources listed there for actually making
it look good.

## 6. Potential directions (longer-term, less certain than section 4)

- **Design**: better backgrounds/props/theme work generally. For real PBR-quality
  textures (not achievable from code alone - see the `MaterialVariant` note
  above): [ambientCG](https://ambientcg.com/), [Poly Haven](https://polyhaven.com/),
  and [cgbookcase](https://www.cgbookcase.com/) are CC0 texture repositories;
  [`MaximumADHD/Roblox-Materials`](https://github.com/MaximumADHD/Roblox-Materials)
  has Roblox's own official PBR material set as raw files;
  [`loominatrx/useful-roblox-resources`](https://github.com/loominatrx/useful-roblox-resources)
  is a broad curated list of Roblox dev tools; the EasyPBR and Texture Library
  Studio plugins apply textures from inside Studio directly; Materialize
  generates normal/roughness maps from a flat image if you're starting from
  scratch. All of these require actually uploading assets to Roblox by hand -
  that's a manual step, not something an agent can do for you.
- **Monetization**: not yet designed. Game passes, developer products, and
  cosmetic-only purchases (avoid pay-to-win, given the game is skill/timing-based)
  are the standard Roblox levers - worth thinking through with Gary before
  building anything, this is a real product decision, not a technical one.
- **Progression**: currently none - no leveling, unlocks, or persistence at all
  (see `okf/open-questions.md`'s "Progression/persistence" item, already flagged
  as deliberately deferred). Retrofitting this later will likely reshape the
  match-end event flow, so it's worth deciding the shape before building much more
  UI around the current win/loss banner.
- **Server size / scale**: currently a strict singleton - one table, one
  concurrent match, per server (see `okf/open-questions.md`'s "standalone vs. hub"
  item). Supporting more tables or a real player cap needs an actual
  architecture change (`SeatManager`/`MatchManager` are module-level singletons
  right now), not a config tweak.
- **Room customization with in-game currency or Robux**: an interesting fit given
  the hub's cell-block layout already exists in the scaffold (`Left_Cell_Blocks`,
  `Right_Cell_Blocks`) - could plausibly become player-ownable/customizable rooms.
  Undesigned beyond that observation.
- A few more worth considering, not requested but seem relevant:
  - **Accessibility**: the entire scoring system is communicated purely through
    red/orange/white color-coding (zones, fists, momentum bar) with no secondary
    signal (shape, icon, sound cue) - likely a real barrier for colorblind
    players, worth a pass at some point.
  - **Leaderboards / spectator mode / a bracket-style tournament format** - all
    natural extensions once there's more than one table.
  - **Basic analytics** (win rates, session length, match completion rate) - not
    urgent, but useful groundwork before any monetization or balance tuning
    decisions get made for real.

## Read next, in order

1. `AGENTS.md` (repo root) - the project constitution, read this first.
2. `okf/index.md` - the knowledge bundle map.
3. `okf/status.md` - current state.
4. `okf/next-actions.md` - what to actually work on (section 4 above).

For a friendlier, more visual walkthrough of all of this, open
[`welcome.html`](welcome.html) in your browser.

## From Gary

This doc and its companion HTML page were AI-generated (with Claude Code) - not
hand-written. If something reads oddly or turns out inaccurate, that's why; flag
it and it'll get fixed, don't treat it as gospel.

The HTML page was built with a tool called `lavish-axi` - a real, public CLI
(`npm install -g lavish-axi`, [GitHub](https://github.com/kunchenguid/lavish-axi))
that turns an HTML file into a live browser review session an AI agent can poll
for your annotations and feedback. You can install and use it directly the same
way, independent of anything else in this repo. The extra guided workflow I used
(playbooks, a default visual design system, step-by-step review-loop discipline)
comes from a curated skill definition layered on top of the raw CLI, which lives
in my own local setup rather than the npm package itself - if you want that same
guided experience rather than just the bare CLI, ask me for the skill file
directly, or read `lavish-axi`'s own `--help` output and GitHub README, which
already covers the core review-loop workflow on its own.

Welcome aboard. Start with `AGENTS.md`, then `okf/index.md` -> `okf/status.md` ->
`okf/next-actions.md`, then come back to sections 5 and 6 here when you're ready
to build.

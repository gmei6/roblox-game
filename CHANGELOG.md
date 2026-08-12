# Changelog - roblox

All notable changes to this project. Newest first.

## Unreleased
- Match UI reworked to actually match the approved `.lavish/ui-concept.html` mockup.
  New `ReplicatedStorage/ChalkShapes` module rasterizes the shapes Roblox GuiObjects
  cannot express - curved target-zone arc bands, the hexagon countdown badge, and the
  tintable fist icon - into runtime EditableImages, so the project stays free of
  external asset ids. Supersedes the rectangular-spokes/emoji-fist approach recorded in
  `okf/agy/d-003-rectangular-spokes-for-arcs.md`. Covered by `tests/ChalkShapes.test.lua`.
- Official `project-init` re-run: fresh scaffold, with the game code, docs, and filled
  okf/AGENTS content merged in from the previous hand-scaffolded repo (preserved with its
  original git history at `../roblox_old`). Scaffold's `session-start`/`session-wrapup`
  skills repaired from the `template-*` asset sources.
- Project scaffolded with `project-init`.

---
type: Decision
mutability: append-only
timestamp: 2026-08-12T00:24:00-04:00
---

# d-003: Rectangular Spokes for UI Arcs and Emoji Fists

## Context
The finalized UI concept relied on SVG `<circle>` arcs and image masks for the scoring fists. Native Roblox UI (without assets or external dependencies like GradientCanvas) does not support drawing curved arc segments or inline SVG paths. 

## Decision
1. **Rectangular Spokes**: We will use standard rectangular `Frame` elements (resembling spokes on a wheel) to represent the target zones instead of attempting to mimic curved arcs.
2. **Text Emoji**: We will use a `TextLabel` rendering the "✊" emoji with corresponding `TextColor3` settings instead of uploading custom image assets for the fist icons.

## Rationale
This keeps the project entirely dependency-free and avoids the need to manage external asset IDs, while still faithfully delivering the intended aesthetic of flat, stark geometry and colored fist trackers.

---
name: promote-model
description: Use when the user wants to generate a low-poly 3D model candidate with TripoSR, review candidates, or promote an approved one into the game (e.g. "promote chair", "@chair move to in-game", "add chair to the game", "what's in considering").
---

# promote-model Skill Instructions

Use this skill's logic whenever the user is working the TripoSR -> Roblox low-poly asset pipeline: generating a candidate model, listing what's pending review, or promoting an approved candidate from `TripoSR/considering/` into `TripoSR/in-game/`.

## Steps

1. **Generating a new candidate**: run TripoSR's `run.py` with `--low-poly` and an explicit named output directory under `considering`, e.g.:
   ```
   conda run -n triposr python TripoSR/run.py <image> --output-dir TripoSR/considering/<name> --low-poly --target-face-count <N>
   ```
   The name is chosen at generation time — there's no separate rename step later.
2. **Listing candidates or in-game items**: `ls TripoSR/considering/` and `ls TripoSR/in-game/`.
3. **Promoting an approved candidate**: from the roblox project root, run:
   ```
   .agents/skills/promote-model/scripts/promote.sh <name>
   ```
   This moves `TripoSR/considering/<name>/` to `TripoSR/in-game/<name>/`. It refuses to run if the candidate doesn't exist or if an in-game item with that name already exists — don't work around this by hand-moving files; surface the error to the user instead.
4. **After promoting**, remind the user this is file staging only: getting the mesh actually visible in-game still requires manually importing it in Roblox Studio ("Import 3D") to obtain an `rbxassetid`, which this skill does not automate.

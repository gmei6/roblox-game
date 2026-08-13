#!/usr/bin/env bash
# Promote a low-poly TripoSR candidate from TripoSR/considering/<name>/ to
# TripoSR/in-game/<name>/. Run from the roblox project root.
set -euo pipefail

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <name>" >&2
    exit 1
fi

name="$1"
considering_dir="TripoSR/considering/${name}"
in_game_dir="TripoSR/in-game/${name}"

if [ ! -d "TripoSR" ]; then
    echo "Error: TripoSR/ not found. Run this script from the roblox project root." >&2
    exit 1
fi

if [ ! -d "$considering_dir" ]; then
    echo "Error: '$considering_dir' does not exist." >&2
    echo "Candidates currently in TripoSR/considering/:" >&2
    ls -1 TripoSR/considering/ 2>/dev/null >&2 || echo "  (none)" >&2
    exit 1
fi

if [ -e "$in_game_dir" ]; then
    echo "Error: '$in_game_dir' already exists. Refusing to overwrite." >&2
    echo "Pick a different name, or remove the existing in-game item first." >&2
    exit 1
fi

mkdir -p "TripoSR/in-game"
mv "$considering_dir" "$in_game_dir"

echo "Promoted '${name}': ${considering_dir} -> ${in_game_dir}"
echo
echo "Reminder: this only staged the files. To actually get it in-game, open"
echo "Roblox Studio and use Import 3D on the mesh under ${in_game_dir}/ to get"
echo "an rbxassetid, then wire that into a MeshPart in src/."

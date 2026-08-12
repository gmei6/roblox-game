#!/usr/bin/env bash
# wire_skill.sh - wire an ~/ai-scoped skill into Claude Code and the link checker.
#
# Exists because the last step (the check-links.sh entry) is the one that gets
# forgotten: both `lavish` and `agy` were missing from it until 2026-07-27, and
# `agy` had been created an hour earlier in the same session.
#
# Usage: wire_skill.sh <skill-name>
#
# Idempotent - safe to re-run on an already-wired skill.
set -euo pipefail

AI="${AI_HOME:-$HOME/ai}"
NAME="${1:-}"

die() { echo "wire_skill: $*" >&2; exit 2; }

[ -n "$NAME" ] || die "usage: wire_skill.sh <skill-name>"
case "$NAME" in */*|.*) die "skill name must be a bare directory name" ;; esac

SRC="$AI/skills/$NAME"
LINK="$HOME/.claude/skills/$NAME"
CHECKS="$AI/policy/check-links.sh"

[ -d "$SRC" ]            || die "no such skill directory: $SRC"
[ -f "$SRC/SKILL.md" ]   || die "$SRC has no SKILL.md"

# The frontmatter name must match the directory, or Claude Code will not load it.
FM=$(sed -n 's/^name:[[:space:]]*//p' "$SRC/SKILL.md" | head -n 1)
[ "$FM" = "$NAME" ] || die "SKILL.md declares name: '$FM' but the directory is '$NAME'"

# 1. Scripts must be executable to be worth shelling out to.
if [ -d "$SRC/scripts" ]; then
  find "$SRC/scripts" -type f \( -name '*.sh' -o -name '*.py' \) -exec chmod +x {} +
  echo "ok   chmod +x $NAME/scripts/*"
fi

# 2. Absolute symlink: the target is a fixed path outside any repo (layout B in
#    references/skill-format.md). Project-scoped skills use a relative link instead.
mkdir -p "$HOME/.claude/skills"
ln -sfn "$SRC" "$LINK"
echo "ok   $LINK -> $SRC"

# 3. The step that gets skipped.
if [ -f "$CHECKS" ]; then
  if grep -q "skills/$NAME\"" "$CHECKS"; then
    echo "ok   already in check-links.sh"
  else
    # Insert after the last existing curated-skill check so the block stays together.
    # Since s-014 the curated links live in ~/.claude-shared/skills, not
    # ~/.claude/skills (which is now itself a symlink to the store). The old
    # pattern matched the pre-s-014 layout and silently stopped matching:
    # under `set -o pipefail` a no-match grep aborted the script at this
    # assignment, before the die below could ever explain why. `|| true` keeps
    # the failure reportable.
    LAST=$(grep -n '^check "\$HOME/\.claude-shared/skills/' "$CHECKS" | tail -n 1 | cut -d: -f1 || true)
    [ -n "$LAST" ] || die "no existing skill checks found in $CHECKS - add the line by hand"
    # Existing lines align the target at column 56: 'check "' (7) +
    # '$HOME/.claude-shared/skills/' (28) + name + '"' (1) + padding, so
    # pad = 55 - 36 - len(name) = 19 - len(name).
    PAD=$(( 19 - ${#NAME} )); [ "$PAD" -ge 1 ] || PAD=1
    LINE=$(printf 'check "$HOME/.claude-shared/skills/%s"%*s"$AI/skills/%s"' \
                  "$NAME" "$PAD" "" "$NAME")
    awk -v n="$LAST" -v l="$LINE" 'NR==n{print; print l; next} {print}' \
        "$CHECKS" >"$CHECKS.tmp" && mv "$CHECKS.tmp" "$CHECKS"
    chmod +x "$CHECKS"
    echo "ok   added to check-links.sh"
  fi
else
  echo "warn no $CHECKS - skipping link-check registration" >&2
fi

echo
echo "Verifying:"
"$CHECKS" | tail -n 3

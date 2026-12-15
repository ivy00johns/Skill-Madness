#!/usr/bin/env bash
# Link the design studio's active skills into every agent's global skill folder.
#   link.sh            link (idempotent; re-run after fetch.sh or editing skills.tsv)
#   link.sh --dry-run  print what would change
#   link.sh --remove   remove only the links this script made
# Targets: ~/.agents/skills (Codex, Agent Skills hosts), ~/.codex/skills, ~/.claude/skills,
# and ~/.hermes/skills/design (Hermes category). A target folder that does not exist is skipped.
# An existing real folder with the same name is never touched.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="$(cd "$HERE/../.." && pwd -P)"            # Skill-Madness checkout
MODE="${1:-link}"
# Overrides for running from a sandbox that mounts these folders elsewhere:
#   TARGET_HOME  home whose agent folders get the links (default $HOME)
#   LINK_ROOT    Skill-Madness path as the agents will see it (default this checkout)
TARGET_HOME="${TARGET_HOME:-$HOME}"
LINK_ROOT="${LINK_ROOT:-$ROOT}"
LINK_HERE="$LINK_ROOT/vendor/design-studio"
ROUTER="$ROOT/skills/workflows/design-studio"
LINK_ROUTER="$LINK_ROOT/skills/workflows/design-studio"

targets=""
for t in "$TARGET_HOME/.agents/skills" "$TARGET_HOME/.codex/skills" "$TARGET_HOME/.claude/skills"; do
  [ -d "$t" ] && targets="$targets $t"
done
if [ -d "$TARGET_HOME/.hermes/skills" ]; then
  mkdir -p "$TARGET_HOME/.hermes/skills/design" 2>/dev/null || true
  targets="$targets $TARGET_HOME/.hermes/skills/design"
fi

act() { if [ "$MODE" = "--dry-run" ]; then echo "[dry-run] $*"; else "$@"; fi; }

link_one() { # name source target_dir
  name="$1"; src="$2"; dir="$3"; dst="$dir/$name"
  if [ "$MODE" = "--remove" ]; then
    if [ -L "$dst" ]; then
      case "$(readlink "$dst")" in "$LINK_HERE"/*|"$LINK_ROUTER") act rm "$dst"; echo "[unlink] $dst";; esac
    fi
    return
  fi
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then echo "[skip] $dst exists and is not a link"; return; fi
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then return; fi
  if [ -L "$dst" ]; then
    case "$(readlink "$dst")" in "$LINK_HERE"/*|"$LINK_ROUTER") ;; *) echo "[skip] $dst links elsewhere: $(readlink "$dst")"; return;; esac
  fi
  act ln -sfn "$src" "$dst"; echo "[link] $dst"
}

for dir in $targets; do
  [ -d "$ROUTER" ] && link_one design-studio "$LINK_ROUTER" "$dir"
  while IFS="$(printf '\t')" read -r name tier path lic; do
    case "$name" in ''|\#*) continue;; esac
    [ "$tier" = active ] || continue
    [ -f "$HERE/upstream/$path/SKILL.md" ] || { echo "[missing] $path (run fetch.sh)"; continue; }
    link_one "$name" "$LINK_HERE/upstream/$path" "$dir"
  done < "$HERE/skills.tsv"
done

if [ "$MODE" != "--remove" ] && [ -d "$TARGET_HOME/.hermes/skills/design" ] && [ ! -f "$TARGET_HOME/.hermes/skills/design/DESCRIPTION.md" ]; then
  act sh -c "printf '%s\n' 'Design studio: direction, layout, type, color, motion, 3D, video and store assets. Start with design-studio.' > '$TARGET_HOME/.hermes/skills/design/DESCRIPTION.md'"
fi
echo "done ($MODE)"

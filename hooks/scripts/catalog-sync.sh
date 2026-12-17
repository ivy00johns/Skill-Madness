#!/usr/bin/env bash
# Advisory only. Never execute scripts from the target checkout or alter the index.
set -euo pipefail

# Recognize a direct commit, ignoring prose, dry runs and compound commands.
python3 -I -c '
import json, shlex, sys
try:
    data = json.load(sys.stdin)
    cmd = (data.get("tool_input") or {}).get("command") or data.get("command")
    if not isinstance(cmd, str) or "\n" in cmd:
        sys.exit(1)
    args = shlex.split(cmd)
except (AttributeError, ValueError):
    sys.exit(1)
sys.exit(0 if args[:2] == ["git", "commit"] and "--dry-run" not in args
         and not any(x in args for x in (";", "&&", "||", "|")) else 1)
' 2>/dev/null || exit 0

project="${CLAUDE_PROJECT_DIR:-$PWD}"
[[ -f "$project/scripts/catalog.sh" && -f "$project/.claude-plugin/plugin.json" ]] || exit 0
if git -C "$project" -c core.fsmonitor=false diff --cached --quiet --no-ext-diff --no-textconv -- \
    skills README.md CLAUDE.md PLAN.md START-HERE.md \
    .claude-plugin/plugin.json .claude-plugin/marketplace.json 2>/dev/null; then
  exit 0
else
  [[ $? -eq 1 ]] || exit 0
fi
# Use only the wrapper's own bundled formatter, never one from the target.
term="$(cd "$(dirname "${BASH_SOURCE[0]}")"/../lib && pwd)/term.sh"
# shellcheck source=/dev/null
if [[ -f "$term" ]]; then . "$term"; fi
type ats_warn >/dev/null 2>&1 || ats_warn() { printf '%s\n' "$*"; }
ats_warn 'catalog-sync: Catalog inputs staged. Run scripts/catalog.sh --check in the trusted Skill Madness checkout and review any fixes before staging.' >&2
exit 0

#!/usr/bin/env bash
# SessionStart and manual fallback share a bounded, read-only context loader.
set -euo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/term.sh
if [[ -f "$dir/lib/term.sh" ]]; then
  . "$dir/lib/term.sh"
else
  . "$dir/../../scripts/lib/term.sh"
fi
if [[ ! -t 0 ]]; then cat >/dev/null || true; fi
python3 "$dir/../lib/session_context.py" "${CLAUDE_PROJECT_DIR:-$PWD}" ||
  ats_warn 'session-start-profile unavailable; check project instructions manually'

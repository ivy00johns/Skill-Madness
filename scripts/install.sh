#!/usr/bin/env bash
#
# install.sh — Install Skill Madness into local agentic tools.
#
# Reads converted artifacts from integrations/ and copies them to the
# appropriate config directories for each tool. Run scripts/convert.sh first.
#
# Usage:
#   scripts/install.sh [OPTIONS] [TOOL ...]
#
# Options:
#   --tool NAME          Install for a single tool (repeatable)
#   --all                Install for all 11 tools
#   --detected           Install only for detected tools (default in non-interactive)
#   --interactive        Force the TUI (default if stdin is a TTY)
#   --no-interactive     Skip the TUI (default if stdin is not a TTY)
#   --parallel           Run installations concurrently
#   --jobs N             Worker count for --parallel (default: nproc / sysctl)
#   --dry-run            Print what would be copied; do not write
#   --wire-hooks         OPT-IN: merge the converted ats-hooks into
#                        ~/.claude/settings.json (backs up first; idempotent).
#                        Default is no-change: only the merge snippet is printed.
#   --help               Print this and exit
#
# Exit codes: 0 success, 1 install error, 2 argument/preflight error
#
# Portions of this script (the per-tool detection helpers and the interactive
# selection UI) are adapted from msitarzewski/agency-agents (MIT). See
# ACKNOWLEDGMENTS.md at the repo root.

set -euo pipefail
# Preview must not populate Python bytecode caches in HOME/project/source.
export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="$SCRIPT_DIR/lib"

# shellcheck source=scripts/lib/term.sh
. "$LIB_DIR/term.sh"
# shellcheck source=scripts/lib/platform.sh
. "$LIB_DIR/platform.sh"

REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
INTEGRATIONS="$REPO_ROOT/integrations"

ALL_TOOLS=(claude-code copilot antigravity agent-skills gemini-cli opencode cursor openclaw qwen kimi aider windsurf)

# Only worker invocations inherit the parent's parsed preview choice.
if [[ "${ATS_INSTALL_WORKER:-}" == "1" ]]; then
  DRY_RUN="${ATS_INSTALL_DRY_RUN:-${DRY_RUN:-false}}"
  case "$DRY_RUN" in
    true|false) : ;;
    *) ats_err "Invalid installer worker dry-run context"; exit 2 ;;
  esac
else
  DRY_RUN=false
fi

# OPT-IN: merge the converted ats-hooks (hooks.json) into ~/.claude/settings.json
# during a claude-code install. Default OFF (no-change) — the installer only ever
# prints the merge snippet unless the user asks. Set by --wire-hooks; also honored
# via ATS_WIRE_HOOKS=1 so parallel workers (which bypass main's arg parsing)
# inherit the choice. Read here, before the worker entry point below.
WIRE_HOOKS=false
[[ "${ATS_WIRE_HOOKS:-}" == "1" ]] && WIRE_HOOKS=true

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------
usage() {
  sed -n '3,23p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

# ---------------------------------------------------------------------------
# Dry-run aware copy helpers
# ---------------------------------------------------------------------------

# install_file <src> <dst>
# Copy src to dst, respecting DRY_RUN. Handles symlink replacement and
# identical-file optimization.
install_file() {
  local src="$1" dst="$2"

  if $DRY_RUN; then
    printf '  [dry-run] would copy: %s -> %s\n' "$src" "$dst"
    return 0
  fi

  mkdir -p "$(dirname "$dst")"

  # Destination is a symlink: replace with regular file
  if [[ -L "$dst" ]]; then
    ats_warn "[install] replaced symlink at $dst"
    rm "$dst"
  fi

  # If files are identical, skip silently (or note at --verbose)
  if [[ -f "$dst" ]] && cmp -s "$src" "$dst"; then
    python3 - "$src" "$dst" <<'PY'
import os, stat, sys
os.chmod(sys.argv[2], stat.S_IMODE(os.stat(sys.argv[1]).st_mode))
PY
    return $?
  fi

  cp -p "$src" "$dst" || return 1
  printf '[install] updated %s\n' "$dst"
}

# install_dir <src_dir> <dst_dir>
# Recursively install all files from src_dir into dst_dir.
install_dir() {
  local src_dir="$1" dst_dir="$2"
  local f rel_path dst_file

  while IFS= read -r -d '' f; do
    rel_path="${f#"${src_dir}"/}"
    dst_file="$dst_dir/$rel_path"
    install_file "$f" "$dst_file"
  done < <(find "$src_dir" -type f -print0 | sort -z)
}

# ---------------------------------------------------------------------------
# Preflight checks
# ---------------------------------------------------------------------------
check_integrations() {
  if [[ ! -d "$INTEGRATIONS" ]]; then
    ats_err "integrations/ not found. Run scripts/convert.sh first."
    exit 2
  fi
}

check_tool_integration() {
  local tool="$1"
  if [[ ! -d "$INTEGRATIONS/$tool" ]]; then
    ats_err "integrations/$tool/ not found. Run: scripts/convert.sh --tool $tool"
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Tool detection
# ---------------------------------------------------------------------------
detect_claude_code()  { [[ -d "${HOME}/.claude" ]]; }
detect_copilot()      { command -v code >/dev/null 2>&1 || [[ -d "${HOME}/.github" || -d "${HOME}/.copilot" ]]; }
detect_antigravity()  { [[ -d "${HOME}/.gemini/antigravity/skills" ]]; }
detect_agent_skills() { command -v codex >/dev/null 2>&1 || [[ -d "${HOME}/.agents/skills" ]]; }
detect_gemini_cli()   { command -v gemini >/dev/null 2>&1 || [[ -d "${HOME}/.gemini" ]]; }
detect_opencode()     { command -v opencode >/dev/null 2>&1 || [[ -d "$PWD/.opencode" ]]; }
detect_cursor()       { command -v cursor >/dev/null 2>&1 || [[ -d "${HOME}/.cursor" ]]; }
detect_openclaw()     { command -v openclaw >/dev/null 2>&1 || [[ -d "${HOME}/.openclaw" ]]; }
detect_qwen()         { command -v qwen >/dev/null 2>&1; }
detect_kimi()         { command -v kimi >/dev/null 2>&1 || [[ -d "${HOME}/.config/kimi" ]]; }
detect_aider()        { command -v aider >/dev/null 2>&1; }
detect_windsurf()     { command -v windsurf >/dev/null 2>&1 || [[ -d "${HOME}/.codeium/windsurf" ]]; }

is_detected() {
  case "$1" in
    claude-code)  detect_claude_code  ;;
    copilot)      detect_copilot      ;;
    antigravity)  detect_antigravity  ;;
    agent-skills) detect_agent_skills ;;
    gemini-cli)   detect_gemini_cli   ;;
    opencode)     detect_opencode     ;;
    cursor)       detect_cursor       ;;
    openclaw)     detect_openclaw     ;;
    qwen)         detect_qwen         ;;
    kimi)         detect_kimi         ;;
    aider)        detect_aider        ;;
    windsurf)     detect_windsurf     ;;
    *)            return 1            ;;
  esac
}

# ---------------------------------------------------------------------------
# Tool labels for TUI
# ---------------------------------------------------------------------------
tool_label() {
  case "$1" in
    claude-code)  printf '%-14s  %s' 'Claude Code'  '(~/.claude/skills/)'          ;;
    copilot)      printf '%-14s  %s' 'Copilot'      '(~/.github + ~/.copilot)'     ;;
    antigravity)  printf '%-14s  %s' 'Antigravity'  '(~/.gemini/antigravity)'      ;;
    agent-skills) printf '%-14s  %s' 'Agent Skills' '(~/.agents/skills, Codex)'    ;;
    gemini-cli)   printf '%-14s  %s' 'Gemini CLI'   '(gemini extension)'           ;;
    opencode)     printf '%-14s  %s' 'OpenCode'     '(.opencode/agents)'           ;;
    cursor)       printf '%-14s  %s' 'Cursor'       '(.cursor/rules)'              ;;
    openclaw)     printf '%-14s  %s' 'OpenClaw'     '(~/.openclaw/alltheskills)'   ;;
    qwen)         printf '%-14s  %s' 'Qwen Code'    '(.qwen/agents)'               ;;
    kimi)         printf '%-14s  %s' 'Kimi Code'    '(~/.config/kimi/agents)'      ;;
    aider)        printf '%-14s  %s' 'Aider'        '(CONVENTIONS.md)'            ;;
    windsurf)     printf '%-14s  %s' 'Windsurf'     '(.windsurfrules)'             ;;
    *)            printf '%s' "$1" ;;
  esac
}

# ---------------------------------------------------------------------------
# Interactive TUI selector
# Sets SELECTED_TOOLS array on exit.
# ---------------------------------------------------------------------------
interactive_select() {
  # Bash 3.2-safe: use indexed arrays with numeric indices
  local i t num
  local n_tools=${#ALL_TOOLS[@]}
  local selected=()
  local detected_map=()

  for (( i=0; i<n_tools; i++ )); do
    t="${ALL_TOOLS[$i]}"
    if is_detected "$t" 2>/dev/null; then
      selected+=(1); detected_map+=(1)
    else
      selected+=(0); detected_map+=(0)
    fi
  done

  while true; do
    printf '\n'
    box_top
    box_row "${C_BOLD}  Skill Madness -- Skill Installer${C_RESET}"
    box_bot
    printf '\n'
    printf '  %sSystem scan:  [*] = detected on this machine%s\n' "${C_DIM}" "${C_RESET}"
    printf '\n'

    for (( i=0; i<n_tools; i++ )); do
      t="${ALL_TOOLS[$i]}"
      num=$(( i + 1 ))
      local label dot chk
      label="$(tool_label "$t")"
      if [[ "${detected_map[$i]}" == "1" ]]; then
        dot="${C_GREEN}[*]${C_RESET}"
      else
        dot="${C_DIM}[ ]${C_RESET}"
      fi
      if [[ "${selected[$i]}" == "1" ]]; then
        chk="${C_GREEN}[x]${C_RESET}"
      else
        chk="${C_DIM}[ ]${C_RESET}"
      fi
      printf '  %s  %s)  %s  %s\n' "$chk" "$num" "$dot" "$label"
    done

    printf '\n'
    printf '  ------------------------------------------------\n'
    printf '  %s[1-%s]%s toggle   %s[a]%s all   %s[n]%s none   %s[d]%s detected\n' \
      "${C_CYAN}" "$n_tools" "${C_RESET}" \
      "${C_CYAN}" "${C_RESET}" \
      "${C_CYAN}" "${C_RESET}" \
      "${C_CYAN}" "${C_RESET}"
    printf '  %s[Enter]%s install   %s[q]%s quit\n' \
      "${C_GREEN}" "${C_RESET}" "${C_RED}" "${C_RESET}"
    printf '\n'
    printf '  >> '

    local input=''
    read -r input </dev/tty || true

    case "$input" in
      q|Q)
        printf '\n'; ats_ok 'Aborted.'; exit 0 ;;
      a|A)
        # shellcheck disable=SC2004 # arithmetic array indexing: $i is conventional bash style
        for (( i=0; i<n_tools; i++ )); do selected[$i]=1; done ;;
      n|N)
        # shellcheck disable=SC2004
        for (( i=0; i<n_tools; i++ )); do selected[$i]=0; done ;;
      d|D)
        # shellcheck disable=SC2004
        for (( i=0; i<n_tools; i++ )); do selected[$i]="${detected_map[$i]}"; done ;;
      '')
        local any=false s
        for s in "${selected[@]}"; do [[ "$s" == "1" ]] && any=true && break; done
        if $any; then
          break
        else
          printf '  %sNothing selected. Pick a tool or press q to quit.%s\n' "${C_YELLOW}" "${C_RESET}"
        fi ;;
      *)
        local toggled=false
        # Allow space-separated or single number input
        for num in $input; do
          if [[ "$num" =~ ^[0-9]+$ ]]; then
            local idx=$(( num - 1 ))
            if (( idx >= 0 && idx < n_tools )); then
              # shellcheck disable=SC2004 # arithmetic array indexing: $idx is conventional
              if [[ "${selected[$idx]}" == "1" ]]; then
                selected[$idx]=0
              else
                selected[$idx]=1
              fi
              toggled=true
            fi
          fi
        done
        if ! $toggled; then
          printf '  %sInvalid input. Enter 1-%s, a/n/d, or q.%s\n' \
            "${C_RED}" "$n_tools" "${C_RESET}"
        fi ;;
    esac

    # Redraw: move cursor up to clear the UI
    local lines=$(( n_tools + 13 ))
    local l
    for (( l=0; l<lines; l++ )); do printf '\033[1A\033[2K'; done
  done

  # Build SELECTED_TOOLS from the selected array
  SELECTED_TOOLS=()
  for (( i=0; i<n_tools; i++ )); do
    [[ "${selected[$i]}" == "1" ]] && SELECTED_TOOLS+=("${ALL_TOOLS[$i]}")
  done
}

# ---------------------------------------------------------------------------
# Installers — one per tool
# ---------------------------------------------------------------------------

install_claude_code() {
  local src="$INTEGRATIONS/claude-code"
  local base_dest="${HOME}/.claude/skills"
  local count=0 skill_dir skill_name dest_dir

  check_tool_integration "claude-code" || return 1

  # Walk category/slug dirs under integrations/claude-code/
  while IFS= read -r -d '' skill_dir; do
    skill_name="$(basename "$skill_dir")"
    local category
    category="$(basename "$(dirname "$skill_dir")")"

    # The hooks layer lives at integrations/claude-code/hooks/ and is installed
    # separately into ~/.claude/ats-hooks/ by install_hooks_claude_code — it is
    # not a skill category, so skip its depth-2 dirs here.
    if [[ "$category" == "hooks" ]]; then
      continue
    fi

    dest_dir="$base_dest/$category/$skill_name"

    # Skip dirs managed by /sync-skills (symlinks at the skill level)
    if [[ -L "$dest_dir" ]]; then
      printf '[install] skipped %s (managed by /sync-skills)\n' "$skill_name" >&2
      continue
    fi

    if $DRY_RUN; then
      printf '  [dry-run] would install: %s -> %s\n' "$skill_dir" "$dest_dir"
      count=$(( count + 1 ))
      continue
    fi

    mkdir -p "$dest_dir"
    install_dir "$skill_dir" "$dest_dir"
    count=$(( count + 1 ))
  done < <(find "$src" -mindepth 2 -maxdepth 2 -type d -print0 | sort -z)

  ats_ok "Claude Code: $count skills -> $base_dest"

  install_hooks_claude_code
}

# ---------------------------------------------------------------------------
# install_hooks_claude_code
# Copy the converted hooks tree to a NAMESPACED target (~/.claude/ats-hooks/),
# never the user's own hook dir, and place hooks.json there too. Does NOT
# auto-merge the user's ~/.claude/settings.json — instead prints the exact
# merge snippet + a one-line instruction. Non-destructive is mandatory.
# (Contract: contracts/hooks/hooks-layer.md §4.)
# ---------------------------------------------------------------------------
install_hooks_claude_code() {
  local hooks_src="$INTEGRATIONS/claude-code/hooks"
  local hooks_json="$INTEGRATIONS/claude-code/hooks.json"
  local dest="${HOME}/.claude/ats-hooks"

  # No hooks artifacts → nothing to do (convert.sh may not have emitted them).
  if [[ ! -d "$hooks_src" ]]; then
    return 0
  fi

  if $DRY_RUN; then
    printf '  [dry-run] would install hooks: %s -> %s\n' "$hooks_src" "$dest"
    [[ -f "$hooks_json" ]] && printf '  [dry-run] would copy: %s -> %s/hooks.json\n' "$hooks_json" "$dest"
    if $WIRE_HOOKS; then
      printf '  [dry-run] would merge hooks.json into %s/.claude/settings.json (backup first)\n' "${HOME}"
    fi
    ats_ok "Claude Code hooks: (dry-run) -> $dest"
    return 0
  fi

  mkdir -p "$dest"
  install_dir "$hooks_src" "$dest"
  if [[ -f "$hooks_json" ]]; then
    install_file "$hooks_json" "$dest/hooks.json"
  fi

  # Preserve executable bits (install_file uses cp which keeps mode, but the
  # source under integrations/ may not be +x if convert ran on a fresh clone).
  [[ -f "$dest/run-with-flags.sh" ]] && chmod +x "$dest/run-with-flags.sh"
  if [[ -d "$dest/scripts" ]]; then
    find "$dest/scripts" -type f \( -name '*.sh' -o -name '*.py' \) -exec chmod +x {} +
  fi
  [[ -f "$dest/lib/hook-flags.sh" ]] && chmod +x "$dest/lib/hook-flags.sh"

  ats_ok "Claude Code hooks: installed -> $dest"

  # Wiring hooks.json into ~/.claude/settings.json is OPT-IN; default is
  # NO-CHANGE. With --wire-hooks (or ATS_WIRE_HOOKS=1) we merge non-destructively;
  # on an interactive TTY we prompt (default no); otherwise we print the
  # copy-paste snippet, preserving the original non-destructive behavior.
  if [[ ! -f "$dest/hooks.json" ]]; then
    return 0
  fi
  if $WIRE_HOOKS; then
    merge_hooks_into_settings "$dest/hooks.json"
  elif [[ -t 0 && "${ATS_INSTALL_WORKER:-}" != "1" ]]; then
    printf '  Merge ats-hooks into ~/.claude/settings.json now? [y/N] '
    local reply=''
    read -r reply </dev/tty || true
    case "$reply" in
      y|Y|yes|YES) merge_hooks_into_settings "$dest/hooks.json" ;;
      *)           print_hooks_merge_snippet "$dest" ;;
    esac
  else
    print_hooks_merge_snippet "$dest"
  fi
}

# ---------------------------------------------------------------------------
# print_hooks_merge_snippet <ats-hooks-dir>
# The original non-destructive path: tell the user hooks are NOT auto-merged and
# print the hooks.json indented for a hand copy-paste into settings.json.
# ---------------------------------------------------------------------------
print_hooks_merge_snippet() {
  local dest="$1"
  ats_info "Claude Code hooks are NOT auto-merged into ~/.claude/settings.json."
  ats_info "To enable, re-run with --wire-hooks, or merge $dest/hooks.json into the \"hooks\" key of ~/.claude/settings.json:"
  if [[ -f "$dest/hooks.json" ]]; then
    sed 's/^/    /' "$dest/hooks.json"
  fi
}

# ---------------------------------------------------------------------------
# merge_hooks_into_settings <hooks-json>
# OPT-IN, non-destructive merge of the converted hooks.json into
# ~/.claude/settings.json. Preserves every existing setting, backs the file up
# before writing, and is idempotent — a hook whose command is already present is
# never duplicated. Never touches settings.json when there is nothing to add.
# All JSON handling is in python3 (stdlib) so escaping/merge is done in one place.
# ---------------------------------------------------------------------------
merge_hooks_into_settings() {
  local hooks_json="$1"
  local settings="${HOME}/.claude/settings.json"

  if [[ ! -f "$hooks_json" ]]; then
    ats_warn "no hooks.json at $hooks_json; nothing to wire"
    return 0
  fi

  local out rc=0
  out="$(
    ATS_SETTINGS="$settings" ATS_HOOKS_JSON="$hooks_json" python3 - <<'PYEOF'
import json, os, shutil, sys
from datetime import datetime, timezone

settings_path = os.environ["ATS_SETTINGS"]
hooks_path = os.environ["ATS_HOOKS_JSON"]

with open(hooks_path) as f:
    incoming = json.load(f).get("hooks", {})

if os.path.isfile(settings_path):
    try:
        with open(settings_path) as f:
            settings = json.load(f)
    except Exception as e:
        sys.stderr.write("[wire-hooks] ERROR ~/.claude/settings.json is not valid JSON (%s); refusing to touch it\n" % e)
        sys.exit(1)
else:
    settings = {}

if not isinstance(settings, dict):
    sys.stderr.write("[wire-hooks] ERROR settings.json top-level is not a JSON object; refusing to touch it\n")
    sys.exit(1)

hooks = settings.setdefault("hooks", {})
if not isinstance(hooks, dict):
    sys.stderr.write("[wire-hooks] ERROR settings.json 'hooks' is not an object; refusing to touch it\n")
    sys.exit(1)

def commands(entry):
    if not isinstance(entry, dict):
        return ()
    return tuple(sorted(
        h.get("command", "") for h in entry.get("hooks", []) if isinstance(h, dict)
    ))

added = 0
migrated = 0
skipped = 0
for event, entries in incoming.items():
    bucket = hooks.setdefault(event, [])
    if not isinstance(bucket, list):
        sys.stderr.write("[wire-hooks] WARN settings hooks['%s'] is not a list; leaving it untouched\n" % event)
        continue
    # Replace only exact entries previously generated by this installer.
    for entry in entries:
        legacy = json.loads(json.dumps(entry))
        for hook in legacy["hooks"]:
            hook["command"] = hook["command"].replace('"$HOME"/.claude/ats-hooks/', '"$CLAUDE_PROJECT_DIR"/.claude/ats-hooks/')
        if legacy != entry and legacy in bucket:
            bucket.remove(legacy)
            migrated += 1
    existing = set()
    for e in bucket:
        existing.update(commands(e))
    for entry in entries:
        cmds = commands(entry)
        # Already wired iff every command in this entry is already present.
        if cmds and all(c in existing for c in cmds):
            skipped += 1
            continue
        bucket.append(entry)
        existing.update(cmds)
        added += 1

if added == 0 and migrated == 0:
    print("added=0 skipped=%d" % skipped)
    sys.exit(0)

# Back up the existing file before the first mutating write.
os.makedirs(os.path.dirname(settings_path), exist_ok=True)
if os.path.isfile(settings_path):
    ts = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S")
    backup = "%s.bak-%s" % (settings_path, ts)
    shutil.copyfile(settings_path, backup)
    sys.stderr.write("[wire-hooks] backed up settings -> %s\n" % backup)

with open(settings_path, "w") as f:
    json.dump(settings, f, indent=2)
    f.write("\n")
print("added=%d skipped=%d" % (added, skipped))
PYEOF
  )" || rc=$?

  if [[ "$rc" -ne 0 ]]; then
    ats_err "hook wiring skipped: could not safely merge into $settings"
    return 1
  fi

  case "$out" in
    added=0\ *) ats_ok "ats-hooks already wired into $settings (no change)" ;;
    *)          ats_ok "ats-hooks wired into $settings ($out)" ;;
  esac
}

install_copilot() {
  local src="$INTEGRATIONS/copilot"
  local dest_github="${HOME}/.github/agents"
  local dest_copilot="${HOME}/.copilot/agents"
  local count=0 f

  check_tool_integration "copilot" || return 1

  if $DRY_RUN; then
    while IFS= read -r -d '' f; do
      local base; base="$(basename "$f")"
      printf '  [dry-run] would copy: %s -> %s\n' "$f" "$dest_github/$base"
      printf '  [dry-run] would copy: %s -> %s\n' "$f" "$dest_copilot/$base"
      count=$(( count + 1 ))
    done < <(find "$src" -maxdepth 1 -name '*.md' -type f -print0 | sort -z)
    ats_ok "Copilot: $count skills (dry-run)"
    return 0
  fi

  mkdir -p "$dest_github" "$dest_copilot"

  while IFS= read -r -d '' f; do
    local base; base="$(basename "$f")"
    install_file "$f" "$dest_github/$base"
    install_file "$f" "$dest_copilot/$base"
    count=$(( count + 1 ))
  done < <(find "$src" -maxdepth 1 -name '*.md' -type f -print0 | sort -z)

  # Also copy reference dirs
  while IFS= read -r -d '' ref_dir; do
    local rname; rname="$(basename "$ref_dir")"
    install_dir "$ref_dir" "$dest_github/$rname"
    install_dir "$ref_dir" "$dest_copilot/$rname"
  done < <(find "$src" -maxdepth 1 -type d -name '*-references' -print0 | sort -z)

  ats_ok "Copilot: $count skills -> $dest_github and $dest_copilot"
}

install_antigravity() {
  local src="$INTEGRATIONS/antigravity"
  local dest="${HOME}/.gemini/antigravity/skills"
  local count=0 skill_dir skill_name

  check_tool_integration "antigravity" || return 1

  while IFS= read -r -d '' skill_dir; do
    skill_name="$(basename "$skill_dir")"
    if $DRY_RUN; then
      printf '  [dry-run] would install: %s -> %s/%s\n' "$skill_dir" "$dest" "$skill_name"
      count=$(( count + 1 ))
      continue
    fi
    mkdir -p "$dest/$skill_name"
    install_dir "$skill_dir" "$dest/$skill_name"
    count=$(( count + 1 ))
  done < <(find "$src" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)

  ats_ok "Antigravity: $count skills -> $dest"
}

install_agent_skills() {
  local src="$INTEGRATIONS/agent-skills"
  local dest="${HOME}/.agents/skills"
  local count=0 skill_dir skill_name

  check_tool_integration "agent-skills" || return 1

  while IFS= read -r -d '' skill_dir; do
    skill_name="$(basename "$skill_dir")"
    if $DRY_RUN; then
      printf '  [dry-run] would install: %s -> %s/%s\n' "$skill_dir" "$dest" "$skill_name"
      count=$(( count + 1 ))
      continue
    fi
    mkdir -p "$dest/$skill_name"
    install_dir "$skill_dir" "$dest/$skill_name"
    count=$(( count + 1 ))
  done < <(find "$src" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)

  ats_ok "Agent Skills: $count skills -> $dest"
}

install_gemini_cli() {
  local src="$INTEGRATIONS/gemini-cli"
  local dest="${HOME}/.gemini/extensions/alltheskills"
  local manifest="$src/gemini-extension.json"
  local skills_dir="$src/skills"
  local count=0 skill_dir skill_name

  check_tool_integration "gemini-cli" || return 1

  if [[ ! -f "$manifest" ]]; then
    ats_err "integrations/gemini-cli/gemini-extension.json missing. Run convert.sh --tool gemini-cli first."
    return 1
  fi

  if $DRY_RUN; then
    printf '  [dry-run] would copy: %s -> %s/gemini-extension.json\n' "$manifest" "$dest"
    while IFS= read -r -d '' skill_dir; do
      skill_name="$(basename "$skill_dir")"
      printf '  [dry-run] would install: %s -> %s/skills/%s\n' "$skill_dir" "$dest" "$skill_name"
      count=$(( count + 1 ))
    done < <(find "$skills_dir" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null | sort -z)
    ats_ok "Gemini CLI: $count skills (dry-run)"
    return 0
  fi

  mkdir -p "$dest/skills"
  install_file "$manifest" "$dest/gemini-extension.json"

  while IFS= read -r -d '' skill_dir; do
    skill_name="$(basename "$skill_dir")"
    mkdir -p "$dest/skills/$skill_name"
    install_dir "$skill_dir" "$dest/skills/$skill_name"
    count=$(( count + 1 ))
  done < <(find "$skills_dir" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null | sort -z)

  ats_ok "Gemini CLI: $count skills -> $dest"
}

install_opencode() {
  local src="$INTEGRATIONS/opencode/agents"
  local dest="$PWD/.opencode/agents"
  local count=0 f base

  check_tool_integration "opencode" || return 1

  if $DRY_RUN; then
    while IFS= read -r -d '' f; do
      base="$(basename "$f")"
      printf '  [dry-run] would copy: %s -> %s/%s\n' "$f" "$dest" "$base"
      count=$(( count + 1 ))
    done < <(find "$src" -maxdepth 1 -name '*.md' -type f -print0 2>/dev/null | sort -z)
    ats_ok "OpenCode: $count skills (dry-run, project-scoped to $PWD)"
    return 0
  fi

  mkdir -p "$dest"
  while IFS= read -r -d '' f; do
    base="$(basename "$f")"
    install_file "$f" "$dest/$base"
    count=$(( count + 1 ))
  done < <(find "$src" -maxdepth 1 -name '*.md' -type f -print0 2>/dev/null | sort -z)

  ats_ok "OpenCode: $count skills -> $dest"
  ats_warn "OpenCode: project-scoped. Run from your project root."
}

install_cursor() {
  local src="$INTEGRATIONS/cursor/rules"
  local dest="$PWD/.cursor/rules"
  local count=0 f base

  check_tool_integration "cursor" || return 1

  if $DRY_RUN; then
    while IFS= read -r -d '' f; do
      base="$(basename "$f")"
      printf '  [dry-run] would copy: %s -> %s/%s\n' "$f" "$dest" "$base"
      count=$(( count + 1 ))
    done < <(find "$src" -maxdepth 1 -name '*.mdc' -type f -print0 2>/dev/null | sort -z)
    ats_ok "Cursor: $count rules (dry-run, project-scoped to $PWD)"
    return 0
  fi

  mkdir -p "$dest"
  while IFS= read -r -d '' f; do
    base="$(basename "$f")"
    install_file "$f" "$dest/$base"
    count=$(( count + 1 ))
  done < <(find "$src" -maxdepth 1 -name '*.mdc' -type f -print0 2>/dev/null | sort -z)

  ats_ok "Cursor: $count rules -> $dest"
  ats_warn "Cursor: project-scoped. Run from your project root."
}

install_openclaw() {
  local src="$INTEGRATIONS/openclaw"
  local dest="${HOME}/.openclaw/alltheskills"
  local count=0 skill_dir skill_name

  check_tool_integration "openclaw" || return 1

  while IFS= read -r -d '' skill_dir; do
    skill_name="$(basename "$skill_dir")"
    if [[ ! -f "$skill_dir/SOUL.md" || ! -f "$skill_dir/AGENTS.md" || ! -f "$skill_dir/IDENTITY.md" ]]; then
      continue
    fi
    if $DRY_RUN; then
      printf '  [dry-run] would install: %s -> %s/%s/{SOUL,AGENTS,IDENTITY}.md\n' \
        "$skill_dir" "$dest" "$skill_name"
      count=$(( count + 1 ))
      continue
    fi
    mkdir -p "$dest/$skill_name"
    install_dir "$skill_dir" "$dest/$skill_name"
    count=$(( count + 1 ))
  done < <(find "$src" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)

  ats_ok "OpenClaw: $count skills -> $dest"
  if command -v openclaw >/dev/null 2>&1 && ! $DRY_RUN; then
    ats_warn "OpenClaw: run 'openclaw gateway restart' to activate new skills"
  fi
}

install_qwen() {
  local src="$INTEGRATIONS/qwen/agents"
  local dest="$PWD/.qwen/agents"
  local count=0 f base

  check_tool_integration "qwen" || return 1

  if $DRY_RUN; then
    while IFS= read -r -d '' f; do
      base="$(basename "$f")"
      printf '  [dry-run] would copy: %s -> %s/%s\n' "$f" "$dest" "$base"
      count=$(( count + 1 ))
    done < <(find "$src" -maxdepth 1 -name '*.md' -type f -print0 2>/dev/null | sort -z)
    ats_ok "Qwen: $count skills (dry-run, project-scoped to $PWD)"
    return 0
  fi

  mkdir -p "$dest"
  while IFS= read -r -d '' f; do
    base="$(basename "$f")"
    install_file "$f" "$dest/$base"
    count=$(( count + 1 ))
  done < <(find "$src" -maxdepth 1 -name '*.md' -type f -print0 2>/dev/null | sort -z)

  ats_ok "Qwen Code: $count skills -> $dest"
  ats_warn "Qwen: project-scoped. Run from your project root."
}

install_kimi() {
  local src="$INTEGRATIONS/kimi"
  local dest="${HOME}/.config/kimi/agents"
  local count=0 skill_dir skill_name

  check_tool_integration "kimi" || return 1

  while IFS= read -r -d '' skill_dir; do
    skill_name="$(basename "$skill_dir")"
    if $DRY_RUN; then
      printf '  [dry-run] would install: %s -> %s/%s/{agent.yaml,system.md}\n' \
        "$skill_dir" "$dest" "$skill_name"
      count=$(( count + 1 ))
      continue
    fi
    mkdir -p "$dest/$skill_name"
    install_dir "$skill_dir" "$dest/$skill_name"
    count=$(( count + 1 ))
  done < <(find "$src" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null | sort -z)

  ats_ok "Kimi Code: $count skills -> $dest"
}

install_aider() {
  local src="$INTEGRATIONS/aider/CONVENTIONS.md"
  local dest="$PWD/CONVENTIONS.md"

  check_tool_integration "aider" || return 1
  if [[ ! -f "$src" ]]; then
    ats_err "integrations/aider/CONVENTIONS.md missing. Run convert.sh --tool aider first."
    return 1
  fi

  if $DRY_RUN; then
    printf '  [dry-run] would copy: %s -> %s\n' "$src" "$dest"
    ats_ok "Aider: (dry-run, project-scoped to $PWD)"
    return 0
  fi

  # Per contract: refuse to overwrite existing file (user-edited project file)
  if [[ -f "$dest" ]]; then
    ats_err "$dest exists; remove or rename before install"
    return 1
  fi

  cp "$src" "$dest"
  ats_ok "Aider: installed -> $dest"
  ats_warn "Aider: project-scoped. Run from your project root."
}

install_windsurf() {
  local src="$INTEGRATIONS/windsurf/.windsurfrules"
  local dest="$PWD/.windsurfrules"

  check_tool_integration "windsurf" || return 1
  if [[ ! -f "$src" ]]; then
    ats_err "integrations/windsurf/.windsurfrules missing. Run convert.sh --tool windsurf first."
    return 1
  fi

  if $DRY_RUN; then
    printf '  [dry-run] would copy: %s -> %s\n' "$src" "$dest"
    ats_ok "Windsurf: (dry-run, project-scoped to $PWD)"
    return 0
  fi

  # Per contract: refuse to overwrite existing file (user-edited project file)
  if [[ -f "$dest" ]]; then
    ats_err "$dest exists; remove or rename before install"
    return 1
  fi

  cp "$src" "$dest"
  ats_ok "Windsurf: installed -> $dest"
  ats_warn "Windsurf: project-scoped. Run from your project root."
}

install_manifest_tool() {
  local t="$1" listing src dest
  listing="$(ats_mktemp_file)"
  if ! python3 "$LIB_DIR/resource_delivery.py" destinations --tool-root "$INTEGRATIONS/$t" \
      --tool "$t" --home "$HOME" --project "$PWD" > "$listing"; then
    rm -f "$listing"; return 1
  fi
  # Validate all destination boundaries before copying the first file.
  if ! python3 - "$listing" "$HOME" "$PWD" "$LIB_DIR" <<'PY'
import os, sys
from pathlib import Path
sys.path.insert(0, sys.argv[4])
from resource_delivery import contained
paths = Path(sys.argv[1]).read_bytes().split(b'\0')[:-1]
for raw in paths[1::2]:
    dest = Path(os.fsdecode(raw))
    root = Path(os.path.abspath(sys.argv[2])) if Path(os.path.abspath(sys.argv[2])) in dest.parents else Path(os.path.abspath(sys.argv[3]))
    # Native sync-managed skill directories remain opt-out; installer never follows.
    parents = []
    for p in dest.parents:
        if p == root: break
        parents.append(p)
    if any(p.is_symlink() for p in parents):
        if '/.claude/skills/' in str(dest): continue
        raise ValueError('symlinked destination parent: ' + str(dest))
    if not dest.is_symlink(): contained(dest, root)
PY
  then rm -f "$listing"; return 1; fi
  if [[ "$t" == "aider" && -e "$PWD/CONVENTIONS.md" ]] || [[ "$t" == "windsurf" && -e "$PWD/.windsurfrules" ]]; then
    if ! $DRY_RUN; then ats_err 'target exists; remove or rename before install'; rm -f "$listing"; return 1; fi
  fi
  while IFS= read -r -d '' src && IFS= read -r -d '' dest; do
    if [[ "$t" == "claude-code" && "$src" == "$INTEGRATIONS/claude-code/hooks"* ]]; then continue; fi
    if [[ "$t" == "claude-code" ]]; then
      local skill_path="${dest#"$HOME/.claude/skills/"}" cat slug
      cat="${skill_path%%/*}"; skill_path="${skill_path#*/}"; slug="${skill_path%%/*}"
      if [[ -L "$HOME/.claude/skills/$cat" || -L "$HOME/.claude/skills/$cat/$slug" ]]; then
        printf '[install] skipped %s (managed by /sync-skills)\n' "$slug" >&2; continue
      fi
    fi
    install_file "$src" "$dest" || { rm -f "$listing"; return 1; }
  done < "$listing"
  rm -f "$listing"
  if [[ "$t" == "claude-code" ]]; then install_hooks_claude_code || return 1; fi
  if $DRY_RUN; then
    if [[ "$t" == "gemini-cli" ]]; then ats_ok 'Gemini CLI: resource inventory (dry-run)'; else ats_ok "$t: resource inventory (dry-run)"; fi
  else
    ats_ok "$t: resource inventory installed"
  fi
}

install_tool() {
  local t="$1"
  if [[ -f "$INTEGRATIONS/$t/.ats-resources.json" ]]; then
    install_manifest_tool "$t"
    return $?
  fi
  ats_warn "$t: legacy integrations lack a resource manifest; regenerate for resource-closed delivery"
  case "$t" in
    claude-code)  install_claude_code  ;;
    copilot)      install_copilot      ;;
    antigravity)  install_antigravity  ;;
    agent-skills) install_agent_skills ;;
    gemini-cli)   install_gemini_cli   ;;
    opencode)     install_opencode     ;;
    cursor)       install_cursor       ;;
    openclaw)     install_openclaw     ;;
    qwen)         install_qwen         ;;
    kimi)         install_kimi         ;;
    aider)        install_aider        ;;
    windsurf)     install_windsurf     ;;
    *)            ats_err "Unknown tool: $t"; return 1 ;;
  esac
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
  local interactive_mode="auto"
  local use_parallel=false
  local parallel_jobs
  parallel_jobs="$(nproc_count)"
  local explicit_tools=()
  local use_all=false
  local use_detected=false

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --tool)          explicit_tools+=("${2:?'--tool requires a value'}"); shift 2 ;;
      --all)           use_all=true; shift ;;
      --detected)      use_detected=true; shift ;;
      --interactive)   interactive_mode="yes"; shift ;;
      --no-interactive) interactive_mode="no"; shift ;;
      --parallel)      use_parallel=true; shift ;;
      --jobs)          parallel_jobs="${2:?'--jobs requires a value'}"; shift 2 ;;
      --dry-run)       DRY_RUN=true; shift ;;
      --wire-hooks)    WIRE_HOOKS=true; shift ;;
      --help|-h)       usage ;;
      -*)              ats_err "Unknown option: $1"; exit 2 ;;
      *)               explicit_tools+=("$1"); shift ;;
    esac
  done

  # Validate explicit tools
  local t valid
  for t in "${explicit_tools[@]+"${explicit_tools[@]}"}"; do
    valid=false
    local v
    for v in "${ALL_TOOLS[@]}"; do [[ "$v" == "$t" ]] && valid=true && break; done
    if ! $valid; then
      ats_err "Unknown tool '$t'. Valid: ${ALL_TOOLS[*]}"
      exit 2
    fi
  done

  check_integrations

  # Workers still parse CLI flags and validate tools before installing. An
  # explicit --dry-run must never be bypassed by this internal entry point.
  if [[ "${ATS_INSTALL_WORKER:-}" == "1" ]]; then
    if [[ ${#explicit_tools[@]} -ne 1 || "${explicit_tools[0]:-}" != "${ATS_INSTALL_TOOL:-}" ]]; then
      ats_err "Installer worker requires one matching --tool"
      exit 2
    fi
    install_tool "${explicit_tools[0]}"
    return $?
  fi

  if $DRY_RUN; then
    ats_header "Skill Madness -- Skill Installer (DRY RUN)"
  else
    ats_header "Skill Madness -- Skill Installer"
  fi

  SELECTED_TOOLS=()

  # Determine selection mode
  if [[ ${#explicit_tools[@]} -gt 0 ]]; then
    SELECTED_TOOLS=("${explicit_tools[@]}")
  elif $use_all; then
    SELECTED_TOOLS=("${ALL_TOOLS[@]}")
  elif $use_detected; then
    for t in "${ALL_TOOLS[@]}"; do
      is_detected "$t" 2>/dev/null && SELECTED_TOOLS+=("$t")
    done
  else
    # Auto-mode: TUI if stdin+stdout are TTY, else detected
    if [[ "$interactive_mode" == "yes" ]] || \
       [[ "$interactive_mode" == "auto" && -t 0 && -t 1 ]]; then
      interactive_select
    else
      printf '\n  Scanning for installed tools...\n\n'
      for t in "${ALL_TOOLS[@]}"; do
        if is_detected "$t" 2>/dev/null; then
          SELECTED_TOOLS+=("$t")
          printf '  %s[*]%s  %s  %sdetected%s\n' \
            "${C_GREEN}" "${C_RESET}" "$(tool_label "$t")" "${C_DIM}" "${C_RESET}"
        else
          printf '  %s[ ]  %s  not found%s\n' "${C_DIM}" "$(tool_label "$t")" "${C_RESET}"
        fi
      done
    fi
  fi

  if [[ ${#SELECTED_TOOLS[@]} -eq 0 ]]; then
    ats_warn "No tools selected or detected. Nothing to install."
    printf '\n'
    ats_dim "  Tip: use --tool <name> to force-install a specific tool."
    ats_dim "  Available: ${ALL_TOOLS[*]}"
    exit 0
  fi

  printf '\n'
  printf '  Repo:       %s\n' "$REPO_ROOT"
  printf '  Installing: %s\n' "${SELECTED_TOOLS[*]}"
  if $DRY_RUN; then
    printf '  Mode:       DRY RUN (no files will be written)\n'
  fi
  printf '\n'

  local installed=0 errors=0
  local n_selected=${#SELECTED_TOOLS[@]}

  if $use_parallel && (( n_selected > 1 )); then
    local install_out_dir
    install_out_dir="$(ats_mktemp_dir)"
    local tools_list
    tools_list="$(ats_mktemp_file)"
    for t in "${SELECTED_TOOLS[@]}"; do printf '%s\n' "$t"; done > "$tools_list"

    # Propagate parsed preview/wiring choices to workers explicitly.
    export ATS_INSTALL_DRY_RUN="$DRY_RUN"
    if $WIRE_HOOKS; then export ATS_WIRE_HOOKS=1; else export ATS_WIRE_HOOKS=0; fi
    # Pass paths as arguments, never splice them into shell source (spaces in
    # worktree paths are ordinary data). Workers inherit the preview flag.
    xargs -P "$parallel_jobs" -I {} sh -c \
      'ATS_INSTALL_TOOL="$3" ATS_INSTALL_WORKER=1 bash "$1" --tool "$3" --no-interactive > "$2/$3" 2>&1' \
      _ "$SCRIPT_DIR/install.sh" "$install_out_dir" {} < "$tools_list"

    for t in "${SELECTED_TOOLS[@]}"; do
      [[ -f "$install_out_dir/$t" ]] && cat "$install_out_dir/$t"
    done
    rm -rf "$install_out_dir" "$tools_list"
    installed=$n_selected
  else
    local i=0
    for t in "${SELECTED_TOOLS[@]}"; do
      (( i++ )) || true
      progress_bar "$i" "$n_selected"
      printf '\n'
      printf '  %s[%s/%s]%s %s\n' "${C_DIM}" "$i" "$n_selected" "${C_RESET}" "$t"
      local rc=0
      install_tool "$t" || rc=$?
      if (( rc != 0 )); then
        errors=$(( errors + 1 ))
      else
        installed=$(( installed + 1 ))
      fi
    done
  fi

  printf '\n'
  box_top
  if $DRY_RUN; then
    box_row "${C_BOLD}  Dry run complete. No files written.${C_RESET}"
  else
    box_row "${C_GREEN}${C_BOLD}  Done! Installed ${installed} tool(s).${C_RESET}"
  fi
  box_bot
  printf '\n'

  if (( errors > 0 )); then
    printf '[install] %d error(s) during install\n' "$errors" >&2
    exit 1
  fi
}

main "$@"

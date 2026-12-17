#!/usr/bin/env bash
#
# convert.sh — Convert canonical SKILL.md files into 11 tool-specific formats.
#
# Reads all skills from skills/**/SKILL.md and writes
# converted output to integrations/<tool>/. Run this before install.sh.
#
# Usage:
#   scripts/convert.sh [--tool <name>] [--out <dir>] [--parallel] [--jobs N] [--help]
#
# Tools:
#   claude-code  antigravity  agent-skills  gemini-cli  opencode  cursor
#   openclaw     qwen         kimi          aider       windsurf  copilot
#   all (default)
#
# Options:
#   --tool NAME      Convert for a single tool only
#   --out DIR        Override output directory (default: integrations/)
#   --parallel       Run per-tool conversions concurrently (--tool all only)
#   --jobs N         Parallel worker count (default: nproc / sysctl)
#   --help           Show this help and exit
#
# Exit codes: 0 success, 1 per-skill error, 2 argument error
#
# The 11-tool target list and the soul/agents body-split used by
# convert_openclaw are adapted from msitarzewski/agency-agents (MIT). See
# ACKNOWLEDGMENTS.md at the repo root.

set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="$SCRIPT_DIR/lib"

# shellcheck source=scripts/lib/term.sh
. "$LIB_DIR/term.sh"
# shellcheck source=scripts/lib/platform.sh
. "$LIB_DIR/platform.sh"
# shellcheck source=scripts/lib/slug.sh
. "$LIB_DIR/slug.sh"
# shellcheck source=scripts/lib/frontmatter.sh
. "$LIB_DIR/frontmatter.sh"

REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_ROOT/integrations"
SKILLS_ROOT="$REPO_ROOT/skills"
TODAY="$(date -u +%Y-%m-%d)"

ALL_TOOLS=(claude-code copilot antigravity agent-skills gemini-cli opencode cursor openclaw qwen kimi aider windsurf)

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------
usage() {
  sed -n '3,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

# ---------------------------------------------------------------------------
# Walk skills in deterministic ASCII order.
# Prints absolute paths of all SKILL.md files, sorted by category/slug.
# Mirrors catalog.sh's inventory filter exactly (the single source of truth for
# "what counts as a shippable skill"): -maxdepth 3 drops bundled node_modules /
# *-workspace SKILL.md scaffolds nested below a skill root, and archive/ +
# in-progress/ are excluded so deprecated and WIP skills never convert to hosts.
# Keep this in lockstep with catalog.sh:_inventory — a divergence is how the
# advertised convertible-skill count drifts from what actually ships.
# ---------------------------------------------------------------------------
collect_skills() {
  find "$SKILLS_ROOT" -maxdepth 3 -name "SKILL.md" -type f 2>/dev/null \
    | grep -v "$SKILLS_ROOT/archive/" \
    | grep -v "$SKILLS_ROOT/in-progress/" \
    | sort
}

# ---------------------------------------------------------------------------
# derive_category_slug <skill_file>
# Sets SKILL_CATEGORY and SKILL_SLUG globals.
# Special case: skills/orchestrator/SKILL.md → category=orchestrator, slug=orchestrator
# ---------------------------------------------------------------------------
derive_category_slug() {
  local file="$1"
  local skill_dir
  skill_dir="$(dirname "$file")"
  SKILL_SLUG="$(basename "$skill_dir")"
  local parent_dir
  parent_dir="$(basename "$(dirname "$skill_dir")")"
  # When parent_dir == "skills", the skill lives directly in skills/<name>/
  # (i.e., orchestrator). Treat category as the slug itself.
  if [[ "$parent_dir" == "skills" ]]; then
    SKILL_CATEGORY="$SKILL_SLUG"
  else
    SKILL_CATEGORY="$parent_dir"
  fi
}

# ---------------------------------------------------------------------------
# write_file_verbose <dest_path> <content_on_stdin>
# Creates parent dirs and writes content from stdin.
# ---------------------------------------------------------------------------
write_file_from_stdin() {
  local dest="$1"
  mkdir -p "$(dirname "$dest")"
  cat > "$dest"
}

# ---------------------------------------------------------------------------
# copy_references <skill_file> <dest_dir>
# Copies skill's references/ dir into dest_dir/references/ if it exists.
# ---------------------------------------------------------------------------
copy_references() {
  local skill_file="$1" dest_dir="$2"
  local refs_src
  refs_src="$(dirname "$skill_file")/references"
  if [[ -d "$refs_src" ]]; then
    mkdir -p "$dest_dir/references"
    python3 "$LIB_DIR/resource_delivery.py" copy-tree --source "$refs_src" --destination "$dest_dir/references"
  fi
}

# ---------------------------------------------------------------------------
# copy_scripts <skill_file> <dest_dir> [prefix]
# Copies skill's scripts/ dir into dest_dir/scripts/ — or dest_dir/<prefix>-scripts/
# when a prefix is given (flat layouts) — preserving executable bits. A converted
# skill whose body points at a bundled script must ship it (PF1); before this,
# converted skills shipped dangling script references.
# ---------------------------------------------------------------------------
copy_scripts() {
  local skill_file="$1" dest_dir="$2" prefix="${3:-}"
  local scripts_src target
  scripts_src="$(dirname "$skill_file")/scripts"
  if [[ -d "$scripts_src" ]]; then
    if [[ -n "$prefix" ]]; then
      target="$dest_dir/${prefix}-scripts"
    else
      target="$dest_dir/scripts"
    fi
    mkdir -p "$target"
    python3 "$LIB_DIR/resource_delivery.py" copy-tree --source "$scripts_src" --destination "$target" || return 2
    # Strip local build/debris dirs that have no business shipping — a skill's
    # scripts/ dir can accumulate npm installs and bytecode caches locally.
    find "$target" -type d \( -name '__pycache__' -o -name 'node_modules' \) -prune -exec rm -rf {} + 2>/dev/null || true
    find "$target" -type f -name '.DS_Store' -delete 2>/dev/null || true
    # Preserve exact source executable modes; do not invent executability.
  fi
}

# ---------------------------------------------------------------------------
# inline_references <skill_file>
# Print each reference file under a ## Reference: <name> header.
# Used by cursor, qwen, kimi. Bundled scripts/ can't be inlined into markdown —
# those converters ship them as a <slug>-scripts/ sibling via copy_scripts.
# ---------------------------------------------------------------------------
inline_references() {
  local skill_file="$1"
  local refs_src ref_file ref_name
  refs_src="$(dirname "$skill_file")/references"
  if [[ -d "$refs_src" ]]; then
    while IFS= read -r ref_file; do
      ref_name="$(basename "$ref_file" .md)"
      printf '\n## Reference: %s\n\n' "$ref_name"
      cat "$ref_file"
    done < <(find "$refs_src" -maxdepth 1 -type f | sort)
  fi
}

# ---------------------------------------------------------------------------
# Converter: claude-code
# Passthrough — preserve full canonical layout + references.
# ---------------------------------------------------------------------------
convert_claude_code() {
  local file="$1" category="$2" slug="$3"
  local dest_dir="$OUT_DIR/claude-code/$category/$slug"
  local dest_file="$dest_dir/SKILL.md"
  mkdir -p "$dest_dir"
  cp "$file" "$dest_file"
  copy_references "$file" "$dest_dir"
  copy_scripts "$file" "$dest_dir"
}

# ---------------------------------------------------------------------------
# convert_hooks_claude_code
# Emit the hooks layer for Claude Code: copy the canonical hooks/ tree into
# integrations/claude-code/hooks/ and generate integrations/claude-code/hooks.json
# in Claude Code settings-hook format. Events map to the run-with-flags wrapper
# under "$HOME"/.claude/ats-hooks/ (the namespaced install target).
# Only Claude Code has a native lifecycle-hook system; other tools skip (see main).
# ---------------------------------------------------------------------------
convert_hooks_claude_code() {
  local hooks_src="$REPO_ROOT/hooks"
  if [[ ! -d "$hooks_src" ]]; then
    ats_warn "hooks: source tree $hooks_src not found — skipping hooks emission"
    return 0
  fi

  local cc_dir="$OUT_DIR/claude-code"
  local hooks_dest="$cc_dir/hooks"
  mkdir -p "$hooks_dest"
  ats_cp_r "$hooks_src" "$hooks_dest"
  # The usage hook calls the same recording engine in source and installed trees.
  mkdir -p "$hooks_dest/scripts/lib"
  cp "$REPO_ROOT/scripts/skill-health.sh" "$hooks_dest/scripts/"
  cp "$REPO_ROOT/scripts/lib/term.sh" "$REPO_ROOT/scripts/lib/frontmatter.sh" "$hooks_dest/scripts/lib/"

  # Preserve executable bits on the wrapper + scripts (ats_cp_r uses cp -r).
  [[ -f "$hooks_dest/run-with-flags.sh" ]] && chmod +x "$hooks_dest/run-with-flags.sh"
  if [[ -d "$hooks_dest/scripts" ]]; then
    find "$hooks_dest/scripts" -type f -name '*.sh' -exec chmod +x {} +
    find "$hooks_dest/scripts" -type f -name '*.py' -exec chmod +x {} +
  fi
  [[ -f "$hooks_dest/lib/hook-flags.sh" ]] && chmod +x "$hooks_dest/lib/hook-flags.sh"

  # Generate hooks.json (Claude Code settings-hook format) from the manifest.
  # Each manifest event maps to: run-with-flags.sh <id>, invoked from the
  # namespaced install dir. python3 stdlib only.
  local manifest="$hooks_src/hooks.manifest.json"
  python3 - "$manifest" > "$cc_dir/hooks.json" <<'PYEOF'
import json, sys
manifest = sys.argv[1]
with open(manifest) as f:
    data = json.load(f)

wrapper = '"$HOME"/.claude/ats-hooks/run-with-flags.sh'
events = {}
for h in data.get("hooks", []):
    ev = h.get("event")
    hid = h.get("id")
    if not ev or not hid:
        continue
    entry = {
        "hooks": [
            {"type": "command", "command": '%s %s' % (wrapper, hid)}
        ]
    }
    events.setdefault(ev, []).append(entry)

# Claude Code settings.json "hooks" shape: { "<Event>": [ { hooks: [...] } ] }
print(json.dumps({"hooks": events}, indent=2))
PYEOF

  ats_ok "Wrote integrations/claude-code/hooks/ + hooks.json"
}

# ---------------------------------------------------------------------------
# Converter: copilot
# Flat layout. Strip agent-role fields. Copy references as <slug>-references/.
# ---------------------------------------------------------------------------
convert_copilot() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused but kept for consistent signature
  local category="$2"
  local dest_dir="$OUT_DIR/copilot"
  local dest_file="$dest_dir/${slug}.md"
  local name version description refs_src
  mkdir -p "$dest_dir"

  name="$(get_field "name" "$file")"
  version="$(get_field "version" "$file")"
  description="$(get_field_raw "description" "$file")"
  local body
  body="$(get_body "$file")"

  # Write stripped frontmatter + body
  {
    printf -- '---\n'
    printf 'name: %s\n' "$name"
    printf 'version: %s\n' "$version"
    # description may be multiline — write as block literal
    printf 'description: |\n'
    while IFS= read -r dline; do
      printf '  %s\n' "$dline"
    done <<< "$description"
    printf -- '---\n'
    printf '%s\n' "$body"
  } > "$dest_file"

  # Emit per-skill stderr warning only when something was actually stripped
  # (avoids false-positive noise on minimal skills with neither field).
  if fm_has_field "allowed-tools" "$file" || fm_has_field "owns" "$file"; then
    printf '[copilot] stripped allowed-tools/owns from %s\n' "$slug" >&2
  fi

  # Copy references + scripts alongside
  refs_src="$(dirname "$file")/references"
  if [[ -d "$refs_src" ]]; then
    mkdir -p "$dest_dir/${slug}-references"
    python3 "$LIB_DIR/resource_delivery.py" copy-tree --source "$refs_src" --destination "$dest_dir/${slug}-references"
  fi
  copy_scripts "$file" "$dest_dir" "$slug"
}

# ---------------------------------------------------------------------------
# Converter: antigravity
# Agent Skills export (standard_export.py); risk/source/date_added ride in
# metadata — they come from the agency-agents integration, not Antigravity (DR-3).
# ---------------------------------------------------------------------------
convert_antigravity() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused but kept for consistent signature
  local category="$2"
  local dest_dir="$OUT_DIR/antigravity/$slug"
  local dest_file="$dest_dir/SKILL.md"
  local description body
  mkdir -p "$dest_dir"

  description="$(get_field_raw "description" "$file")"
  body="$(get_body "$file")"

  {
    printf -- '---\n'
    printf 'name: %s\n' "$slug"
    printf 'description: |\n'
    while IFS= read -r dline; do
      printf '  %s\n' "$dline"
    done <<< "$description"
    printf -- '---\n'
    printf '%s\n' "$body"
  } > "$dest_file"

  python3 "$LIB_DIR/standard_export.py" "$file" "$dest_file" \
    --meta risk=low --meta source=alltheskills --meta "date_added=$TODAY"
  copy_references "$file" "$dest_dir"
  copy_scripts "$file" "$dest_dir"
}

# ---------------------------------------------------------------------------
# Converter: agent-skills
# The Agent Skills standard layout (agentskills.io): <slug>/SKILL.md with the
# six-field core frontmatter, installed to ~/.agents/skills/ — read by Codex
# (user scope; repos use .agents/skills/) and other standard hosts (DR-2).
# ---------------------------------------------------------------------------
convert_agent_skills() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused but kept for consistent signature
  local category="$2"
  local dest_dir="$OUT_DIR/agent-skills/$slug"
  mkdir -p "$dest_dir"

  python3 "$LIB_DIR/standard_export.py" "$file" "$dest_dir/SKILL.md"
  copy_references "$file" "$dest_dir"
  copy_scripts "$file" "$dest_dir"
}

# ---------------------------------------------------------------------------
# Converter: gemini-cli
# Per-skill: name + description frontmatter. Manifest written once at end.
# ---------------------------------------------------------------------------
convert_gemini_cli() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local dest_dir="$OUT_DIR/gemini-cli/skills/$slug"
  local dest_file="$dest_dir/SKILL.md"
  local description body
  mkdir -p "$dest_dir"

  description="$(get_field_raw "description" "$file")"
  body="$(get_body "$file")"

  {
    printf -- '---\n'
    printf 'name: %s\n' "$slug"
    printf 'description: |\n'
    while IFS= read -r dline; do
      printf '  %s\n' "$dline"
    done <<< "$description"
    printf -- '---\n'
    printf '%s\n' "$body"
  } > "$dest_file"

  python3 "$LIB_DIR/standard_export.py" "$file" "$dest_file"
  copy_references "$file" "$dest_dir"
  copy_scripts "$file" "$dest_dir"
}

write_gemini_manifest() {
  local manifest="$OUT_DIR/gemini-cli/gemini-extension.json"
  mkdir -p "$OUT_DIR/gemini-cli"
  cat > "$manifest" <<'JSON'
{
  "name": "alltheskills",
  "version": "1.0.0"
}
JSON
}

# ---------------------------------------------------------------------------
# Converter: opencode
# name (original), description, mode=subagent, color=#6B7280
# ---------------------------------------------------------------------------
convert_opencode() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local dest_dir="$OUT_DIR/opencode/agents"
  local dest_file="$dest_dir/${slug}.md"
  local name description body
  mkdir -p "$dest_dir"

  name="$(get_field "name" "$file")"
  description="$(get_field_raw "description" "$file")"
  body="$(get_body "$file")"

  {
    printf -- '---\n'
    printf 'name: %s\n' "$name"
    printf 'description: |\n'
    while IFS= read -r dline; do
      printf '  %s\n' "$dline"
    done <<< "$description"
    printf 'mode: subagent\n'
    printf "color: '#6B7280'\n"
    printf -- '---\n'
    printf '%s\n' "$body"
  } > "$dest_file"

  # Copy references + scripts as <slug>-*/ siblings
  local refs_src
  refs_src="$(dirname "$file")/references"
  if [[ -d "$refs_src" ]]; then
    mkdir -p "$dest_dir/${slug}-references"
    python3 "$LIB_DIR/resource_delivery.py" copy-tree --source "$refs_src" --destination "$dest_dir/${slug}-references"
  fi
  copy_scripts "$file" "$dest_dir" "$slug"
}

# ---------------------------------------------------------------------------
# Converter: cursor
# description/globs/alwaysApply frontmatter + inline references.
# ---------------------------------------------------------------------------
convert_cursor() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local dest_dir="$OUT_DIR/cursor/rules"
  local dest_file="$dest_dir/${slug}.mdc"
  local description body
  mkdir -p "$dest_dir"

  description="$(get_field_raw "description" "$file")"
  body="$(get_body "$file")"

  {
    printf -- '---\n'
    printf 'description: |\n'
    while IFS= read -r dline; do
      printf '  %s\n' "$dline"
    done <<< "$description"
    printf 'globs: ""\n'
    printf 'alwaysApply: false\n'
    printf -- '---\n'
    printf '%s\n' "$body"
    inline_references "$file"
  } > "$dest_file"
  copy_scripts "$file" "$dest_dir" "$slug"
}

# ---------------------------------------------------------------------------
# Converter: openclaw
# Split body by ## headers into SOUL.md / AGENTS.md + IDENTITY.md.
# ---------------------------------------------------------------------------

# Classify a ## header line as "soul" or "agents"
_classify_header() {
  local hdr_lower="$1"
  if echo "$hdr_lower" | grep -qiE '(identity|learning.*memory|communication|style|critical.rule|rules you must follow)'; then
    printf 'soul'
  else
    printf 'agents'
  fi
}

convert_openclaw() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local dest_dir="$OUT_DIR/openclaw/$slug"
  local name description body
  mkdir -p "$dest_dir"

  name="$(get_field "name" "$file")"
  description="$(get_field_raw "description" "$file")"
  body="$(get_body "$file")"

  # --- Split body into SOUL vs AGENTS sections ---
  local soul_tmp agents_tmp
  soul_tmp="$(ats_mktemp_file)"
  agents_tmp="$(ats_mktemp_file)"
  # shellcheck disable=SC2064 # we want current values of soul_tmp/agents_tmp captured now
  trap "rm -f '$soul_tmp' '$agents_tmp'" RETURN

  local current_target="agents"
  local current_section=""
  local has_headers=0

  while IFS= read -r line; do
    if [[ "$line" =~ ^##[[:space:]] ]]; then
      has_headers=1
      # Flush previous section
      if [[ -n "$current_section" ]]; then
        if [[ "$current_target" == "soul" ]]; then
          printf '%s' "$current_section" >> "$soul_tmp"
        else
          printf '%s' "$current_section" >> "$agents_tmp"
        fi
      fi
      current_section=""

      local hdr_lower
      hdr_lower="$(printf '%s' "$line" | tr '[:upper:]' '[:lower:]')"
      current_target="$(_classify_header "$hdr_lower")"
    fi
    current_section="${current_section}${line}
"
  done <<< "$body"

  # Flush final section
  if [[ -n "$current_section" ]]; then
    if [[ "$current_target" == "soul" ]]; then
      printf '%s' "$current_section" >> "$soul_tmp"
    else
      printf '%s' "$current_section" >> "$agents_tmp"
    fi
  fi

  # Write SOUL.md
  if [[ "$has_headers" -eq 0 ]]; then
    # No headers: put everything in AGENTS, SOUL is a placeholder
    printf '# %s\n' "$name" > "$dest_dir/SOUL.md"
    {
      printf '%s\n' "$body"
    } > "$dest_dir/AGENTS.md"
  else
    local soul_content agents_content
    soul_content="$(cat "$soul_tmp")"
    agents_content="$(cat "$agents_tmp")"

    if [[ -n "$soul_content" ]]; then
      printf '%s\n' "$soul_content" > "$dest_dir/SOUL.md"
    else
      printf '# %s\n' "$name" > "$dest_dir/SOUL.md"
    fi

    {
      if [[ -n "$agents_content" ]]; then
        printf '%s\n' "$agents_content"
      fi
      # Footer for references
      local refs_src
      refs_src="$(dirname "$file")/references"
      if [[ -d "$refs_src" ]]; then
        printf '\n> Additional context: see references/\n'
      fi
    } > "$dest_dir/AGENTS.md"
  fi

  # Write IDENTITY.md — 3-line format with robot emoji (Slice A default)
  {
    printf '# \xf0\x9f\xa4\x96 %s\n' "$name"
    # description on next line, collapsed to one line
    printf '%s\n' "$(get_field "description" "$file")"
  } > "$dest_dir/IDENTITY.md"

  # Copy references + scripts
  copy_references "$file" "$dest_dir"
  copy_scripts "$file" "$dest_dir"
}

# ---------------------------------------------------------------------------
# Converter: qwen
# name, description, optional tools (mapped from allowed_tools).
# Body + inline references.
# ---------------------------------------------------------------------------
convert_qwen() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local dest_dir="$OUT_DIR/qwen/agents"
  local dest_file="$dest_dir/${slug}.md"
  local description body allowed_tools_csv
  mkdir -p "$dest_dir"

  description="$(get_field_raw "description" "$file")"
  body="$(get_body "$file")"
  # Map allowed-tools (comma-separated list from get_field; the deprecated
  # allowed_tools alias is honored by the parser) to qwen's tools field
  allowed_tools_csv="$(get_field "allowed-tools" "$file")"

  {
    printf -- '---\n'
    printf 'name: %s\n' "$slug"
    printf 'description: |\n'
    while IFS= read -r dline; do
      printf '  %s\n' "$dline"
    done <<< "$description"
    if [[ -n "$allowed_tools_csv" ]]; then
      printf 'tools: %s\n' "$allowed_tools_csv"
    fi
    printf -- '---\n'
    printf '%s\n' "$body"
    inline_references "$file"
  } > "$dest_file"
  copy_scripts "$file" "$dest_dir" "$slug"
}

# ---------------------------------------------------------------------------
# Converter: kimi
# agent.yaml + system.md with inline references.
# ---------------------------------------------------------------------------
convert_kimi() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local dest_dir="$OUT_DIR/kimi/$slug"
  local name description body
  mkdir -p "$dest_dir"

  name="$(get_field "name" "$file")"
  description="$(get_field "description" "$file")"
  body="$(get_body "$file")"

  cat > "$dest_dir/agent.yaml" <<YAML
version: 1
agent:
  name: ${slug}
  extend: default
  system_prompt_path: ./system.md
YAML

  {
    printf '# %s\n\n' "$name"
    printf '%s\n\n' "$description"
    printf '%s\n' "$body"
    inline_references "$file"
  } > "$dest_dir/system.md"
  copy_scripts "$file" "$dest_dir"
}

# ---------------------------------------------------------------------------
# Accumulator: aider
# All skills concatenated into one CONVENTIONS.md.
# ---------------------------------------------------------------------------
AIDER_TMP=''
WINDSURF_TMP=''
AIDER_COUNT=0
WINDSURF_COUNT=0

init_accumulators() {
  AIDER_TMP="$(ats_mktemp_file)"
  WINDSURF_TMP="$(ats_mktemp_file)"

  cat > "$AIDER_TMP" <<'HEADER'
# Skill Madness — Skill Conventions
#
# Generated by scripts/convert.sh — do not edit manually.
# Source: https://github.com/ivy00johns/Skill-Madness
#
# To activate a skill in Aider, reference it by name in your prompt, e.g.:
#   "Apply the backend-agent skill to refactor this service."
#
HEADER

  cat > "$WINDSURF_TMP" <<'HEADER'
# Skill Madness — Skill Rules for Windsurf
#
# Generated by scripts/convert.sh — do not edit manually.
#
HEADER
}

finalize_accumulators() {
  if [[ "$_DO_AIDER" == "1" || "$_DO_ALL" == "1" ]]; then
    mkdir -p "$OUT_DIR/aider"
    cp "$AIDER_TMP" "$OUT_DIR/aider/CONVENTIONS.md"
  fi
  if [[ "$_DO_WINDSURF" == "1" || "$_DO_ALL" == "1" ]]; then
    mkdir -p "$OUT_DIR/windsurf"
    cp "$WINDSURF_TMP" "$OUT_DIR/windsurf/.windsurfrules"
  fi
}

accumulate_aider() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local name body

  name="$(get_field "name" "$file")"
  body="$(get_body "$file")"

  {
    printf -- '\n---\n\n'
    printf '## %s\n\n' "$name"
    printf '> %s\n\n' "$(get_field "description" "$file")"
    printf '%s\n' "$body"
    if [[ -d "$(dirname "$file")/scripts" || -d "$(dirname "$file")/assets" || -d "$(dirname "$file")/template" || -d "$(dirname "$file")/eval-viewer" ]]; then
      printf '\n> Resource contract: set SKILL_ROOT to project `.ats-skills/aider/skills/%s`; read `.ats-runtime.json`. Credentials and missing checkout dependencies are explicit inputs, never bundled.\n' "$slug"
    fi
  } >> "$AIDER_TMP"

  # Warn about skipped references
  local refs_src
  refs_src="$(dirname "$file")/references"
  if [[ -d "$refs_src" ]]; then
    printf '[aider] skipped references for %s\n' "$slug" >&2
  fi
  AIDER_COUNT=$(( AIDER_COUNT + 1 ))
}

accumulate_windsurf() {
  local file="$1" slug="$3"
  # shellcheck disable=SC2034 # category unused
  local category="$2"
  local name body

  name="$(get_field "name" "$file")"
  body="$(get_body "$file")"

  {
    printf '\n'
    repeat_char '=' 80
    printf '\n## %s\n%s\n' "$name" "$(get_field "description" "$file")"
    repeat_char '=' 80
    printf '\n\n%s\n' "$body"
    if [[ -d "$(dirname "$file")/scripts" || -d "$(dirname "$file")/assets" || -d "$(dirname "$file")/template" || -d "$(dirname "$file")/eval-viewer" ]]; then
      printf '\n> Resource contract: set SKILL_ROOT to project `.ats-skills/windsurf/skills/%s`; read `.ats-runtime.json`. Credentials and missing checkout dependencies are explicit inputs, never bundled.\n' "$slug"
    fi
  } >> "$WINDSURF_TMP"

  # Warn about skipped references
  local refs_src
  refs_src="$(dirname "$file")/references"
  if [[ -d "$refs_src" ]]; then
    printf '[windsurf] skipped references for %s\n' "$slug" >&2
  fi
  WINDSURF_COUNT=$(( WINDSURF_COUNT + 1 ))
}

# ---------------------------------------------------------------------------
# process_skill <file> <tool>
# Dispatch to the correct converter.
# Returns: 0 ok, 1 skip (requires_claude_code + non-cc tool), 2 hard error.
# ---------------------------------------------------------------------------
process_skill() {
  local file="$1" tool="$2"
  local category slug

  derive_category_slug "$file"
  category="$SKILL_CATEGORY"
  slug="$SKILL_SLUG"

  # Check capability resolver / requires_claude_code
  local res_status
  local res_json res_code=0
  res_json="$(python3 "$LIB_DIR/capability_resolver.py" --skill "$file" --tool "$tool" --json)" || res_code=$?
  if (( res_code > 2 )) || [[ -z "$res_json" ]]; then
    printf '[convert] ERROR: capability resolution failed: %s\n' "$file" >&2
    return 2
  fi
  res_status="$(printf '%s' "$res_json" | python3 -c 'import sys,json; d=json.load(sys.stdin); assert d["status"] in ("ALLOWED","SKIPPED","REFUSED"); print(d["status"],d.get("reason",""))')" || return 2
  if [[ "$res_status" == SKIPPED* ]]; then
    printf '[convert] skipping %s/%s for %s (%s)\n' \
      "$category" "$slug" "$tool" "${res_status#SKIPPED }" >&2
    return 1
  elif [[ "$res_status" == REFUSED* ]]; then
    printf '[convert] refusing %s/%s for %s (%s)\n' \
      "$category" "$slug" "$tool" "${res_status#REFUSED }" >&2
    return 1
  fi

  # Resource preflight before legacy companion copies can follow any symlink.
  python3 - "$LIB_DIR" "$file" <<'PY' || return 2
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
from resource_delivery import resource_files
resource_files(Path(sys.argv[2]).parent)
PY
  case "$tool" in
    claude-code)  convert_claude_code  "$file" "$category" "$slug" ;;
    copilot)      convert_copilot      "$file" "$category" "$slug" ;;
    antigravity)  convert_antigravity  "$file" "$category" "$slug" ;;
    agent-skills) convert_agent_skills "$file" "$category" "$slug" ;;
    gemini-cli)   convert_gemini_cli   "$file" "$category" "$slug" ;;
    opencode)     convert_opencode     "$file" "$category" "$slug" ;;
    cursor)       convert_cursor       "$file" "$category" "$slug" ;;
    openclaw)     convert_openclaw     "$file" "$category" "$slug" ;;
    qwen)         convert_qwen         "$file" "$category" "$slug" ;;
    kimi)         convert_kimi         "$file" "$category" "$slug" ;;
    aider)        accumulate_aider     "$file" "$category" "$slug" ;;
    windsurf)     accumulate_windsurf  "$file" "$category" "$slug" ;;
    *) printf '[convert] ERROR: unknown tool: %s\n' "$tool" >&2; return 2 ;;
  esac || return 2
  python3 "$LIB_DIR/resource_delivery.py" bundle --skill "$file" \
    --tool-root "$OUT_DIR/$tool" --tool "$tool" --category "$category" --slug "$slug" || return 2
}

# ---------------------------------------------------------------------------
# run_tool <tool>
# Walk all skills for a single tool. Returns counts: processed skipped errors.
# ---------------------------------------------------------------------------
run_tool() {
  local tool="$1"
  local processed=0 skipped=0 errors=0
  local file
  python3 "$LIB_DIR/resource_delivery.py" prepare --tool-root "$OUT_DIR/$tool" --tool "$tool" || { printf '0 0 1\n'; return 0; }

  while IFS= read -r file; do
    # Validate frontmatter exists
    if ! fm_check "$file" 2>/dev/null; then
      printf '[convert] ERROR: %s: malformed frontmatter — aborting conversion\n' "$file" >&2
      errors=$(( errors + 1 ))
      continue
    fi

    local name
    name="$(get_field "name" "$file")"
    if [[ -z "$name" ]]; then
      printf '[convert] ERROR: %s: missing required field "name"\n' "$file" >&2
      errors=$(( errors + 1 ))
      continue
    fi

    local rc=0
    process_skill "$file" "$tool" || rc=$?
    case "$rc" in
      0) processed=$(( processed + 1 )) ;;
      1) skipped=$(( skipped + 1 ))   ;;
      *) errors=$(( errors + 1 ))     ;;
    esac
  done < <(collect_skills)

  printf '%s %s %s\n' "$processed" "$skipped" "$errors"
}

# ---------------------------------------------------------------------------
# Parallel worker entry point.
# When ATS_INSTALL_WORKER=1, run a single tool and exit.
# (Used by parallel mode — parent spawns this script per tool.)
# ---------------------------------------------------------------------------
# Workers are dispatched only after main parses and validates their CLI context.

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
  local tool="all"
  local use_parallel=false
  local parallel_jobs
  parallel_jobs="$(nproc_count)"
  _DO_ALL=0
  _DO_AIDER=0
  _DO_WINDSURF=0

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --tool)     tool="${2:?'--tool requires a value'}"; shift 2 ;;
      --out)      OUT_DIR="${2:?'--out requires a value'}"; shift 2 ;;
      --parallel) use_parallel=true; shift ;;
      --jobs)     parallel_jobs="${2:?'--jobs requires a value'}"; shift 2 ;;
      --help|-h)  usage ;;
      *)          ats_err "Unknown option: $1"; exit 2 ;;
    esac
  done

  # Validate tool argument
  local valid=false t
  for t in "${ALL_TOOLS[@]}" all; do
    [[ "$t" == "$tool" ]] && valid=true && break
  done
  if ! $valid; then
    ats_err "Unknown tool '$tool'. Valid: ${ALL_TOOLS[*]} all"
    exit 2
  fi

  if [[ ! "$parallel_jobs" =~ ^[1-9][0-9]*$ ]]; then
    ats_err "--jobs must be a positive integer"; exit 2
  fi
  if [[ "${ATS_CONVERT_WORKER:-}" == "1" ]]; then
    if [[ "$tool" == "all" || "$tool" != "${ATS_CONVERT_TOOL:-}" ]]; then
      ats_err "Converter worker requires one matching --tool"; exit 2
    fi
    local worker_counts
    worker_counts="$(run_tool "$tool")" || return 1
    printf '%s\n' "$worker_counts"
    [[ "${worker_counts##* }" == "0" ]]
    return $?
  fi

  local tools_to_run=()
  if [[ "$tool" == "all" ]]; then
    tools_to_run=("${ALL_TOOLS[@]}")
    _DO_ALL=1
  else
    tools_to_run=("$tool")
    [[ "$tool" == "aider" ]]    && _DO_AIDER=1
    [[ "$tool" == "windsurf" ]] && _DO_WINDSURF=1
  fi

  # Initialize accumulator temp files (needed before worker dispatch).
  # This trap replaces the one lib/frontmatter.sh registered at source time,
  # so it must also clear the frontmatter parse cache.
  init_accumulators
  trap 'rm -f "$AIDER_TMP" "$WINDSURF_TMP"; fm_cache_clear' EXIT

  ats_header "Skill Madness — Converting skills to tool-specific formats"
  printf '  Repo:    %s\n' "$REPO_ROOT"
  printf '  Output:  %s\n' "$OUT_DIR"
  printf '  Tools:   %s\n' "${tools_to_run[*]}"
  printf '  Date:    %s\n' "$TODAY"
  printf '\n'

  local total_processed=0 total_skipped=0 total_errors=0
  local n_tools=${#tools_to_run[@]}

  if $use_parallel && [[ "${#tools_to_run[@]}" -gt 1 ]]; then
    # Parallel path: spawn one worker per tool.
    # Tools that accumulate (aider, windsurf) must run in the parent process
    # because they write to shared temp files. Run them serially after.
    local parallel_tools=()
    local serial_tools=()
    for t in "${tools_to_run[@]}"; do
      case "$t" in
        aider|windsurf) serial_tools+=("$t") ;;
        *)              parallel_tools+=("$t") ;;
      esac
    done

    local par_out_dir
    par_out_dir="$(ats_mktemp_dir)"

    ats_info "Parallel mode: ${#parallel_tools[@]} tools in parallel, ${#serial_tools[@]} serial (aider/windsurf)"

    if [[ ${#parallel_tools[@]} -gt 0 ]]; then
      # Export context for worker subshells
      # CLI arguments carry immutable paths; worker validates before dispatch.
      local pt
      # Write tool names to a temp file for xargs
      local tools_list
      tools_list="$(ats_mktemp_file)"
      for pt in "${parallel_tools[@]}"; do printf '%s\n' "$pt"; done > "$tools_list"
      # shellcheck disable=SC2016 # xargs shell uses single quotes intentionally
      xargs -P "$parallel_jobs" -I {} sh -c \
        'ATS_CONVERT_TOOL="$4" ATS_CONVERT_WORKER=1 bash "$1" --tool "$4" --out "$2" > "$3/$4.counts" 2> "$3/$4.log"; printf "%s\\n" "$?" > "$3/$4.status"' \
        _ "$SCRIPT_DIR/convert.sh" "$OUT_DIR" "$par_out_dir" {} < "$tools_list"
      rm -f "$tools_list"

      for pt in "${parallel_tools[@]}"; do
        cat "$par_out_dir/$pt.log" >&2
        local p s e worker_status
        read -r p s e < "$par_out_dir/$pt.counts" || { p=0; s=0; e=1; }
        worker_status="$(cat "$par_out_dir/$pt.status")"
        if [[ ! "$p $s $e" =~ ^[0-9]+[[:space:]][0-9]+[[:space:]][0-9]+$ ]]; then p=0; s=0; e=1; fi
        if [[ "$worker_status" != "0" && "$e" == "0" ]]; then e=1; fi
        total_processed=$(( total_processed + p ))
        total_skipped=$(( total_skipped + s ))
        total_errors=$(( total_errors + e ))
        ats_ok "$pt: $p converted, $s skipped, $e errors"
      done
      rm -rf "$par_out_dir"
    fi

    for t in "${serial_tools[@]}"; do
      ats_header "Converting: $t"
      local counts
      counts="$(run_tool "$t")"
      local p s e
      p="$(printf '%s' "$counts" | awk '{print $1}')"
      s="$(printf '%s' "$counts" | awk '{print $2}')"
      e="$(printf '%s' "$counts" | awk '{print $3}')"
      total_processed=$(( total_processed + p ))
      total_skipped=$(( total_skipped + s ))
      total_errors=$(( total_errors + e ))
      ats_ok "$t: $p converted, $s skipped, $e errors"
    done
  else
    # Sequential path
    local i=0
    for t in "${tools_to_run[@]}"; do
      (( i++ )) || true
      progress_bar "$i" "$n_tools"
      printf '\n'
      ats_header "Converting: $t ($i/$n_tools)"

      local counts
      counts="$(run_tool "$t")"
      local p s e
      p="$(printf '%s' "$counts" | awk '{print $1}')"
      s="$(printf '%s' "$counts" | awk '{print $2}')"
      e="$(printf '%s' "$counts" | awk '{print $3}')"
      total_processed=$(( total_processed + p ))
      total_skipped=$(( total_skipped + s ))
      total_errors=$(( total_errors + e ))
      ats_ok "$t: $p converted, $s skipped, $e errors"

    done
  fi

  # Finalize accumulated single-file outputs
  finalize_accumulators

  # Hooks layer emission (contract: contracts/hooks/hooks-layer.md §4).
  # Only Claude Code has a native lifecycle-hook system; emit its hooks tree +
  # hooks.json. Every other tool is logged as unsupported (do not fabricate
  # hook support for tools that lack a hook runtime).
  for t in "${tools_to_run[@]}"; do
    if [[ "$t" == "claude-code" ]]; then
      convert_hooks_claude_code
    else
      ats_info "hooks: unsupported for $t"
    fi
  done

  if [[ "$tool" == "all" || "$tool" == "aider" ]]; then
    ats_ok "Wrote integrations/aider/CONVENTIONS.md"
  fi
  if [[ "$tool" == "all" || "$tool" == "windsurf" ]]; then
    ats_ok "Wrote integrations/windsurf/.windsurfrules"
  fi

  # Emit extension metadata once, regardless of worker mode, then seal inventory.
  for t in "${tools_to_run[@]}"; do
    if [[ "$t" == "gemini-cli" ]]; then write_gemini_manifest; fi
    if (( total_errors == 0 )); then
      python3 "$LIB_DIR/resource_delivery.py" finish --tool-root "$OUT_DIR/$t" \
        --tool "$t" --skills-root "$SKILLS_ROOT" || total_errors=$(( total_errors + 1 ))
    fi
  done

  # Stderr summary (contract requirement)
  printf '[convert] processed %d skills across %d tools (%d skipped, %d errors)\n' \
    "$total_processed" "$n_tools" "$total_skipped" "$total_errors" >&2

  if (( total_errors > 0 )); then
    exit 1
  fi
}

main "$@"

#!/usr/bin/env bats

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME/.claude/memory" "$HOME/.claude/projects/known/memory" "$HOME/project/.claude"
  cd "$HOME/project"
  export CLAUDE_PROJECT_DIR="$(pwd -P)"
  export LOADER="$BATS_TEST_DIRNAME/../../../hooks/scripts/session-start-profile.sh"
  printf 'GLOBAL' > "$HOME/.claude/memory/MEMORY.md"
  printf 'PROJECT' > "$HOME/.claude/projects/known/memory/MEMORY.md"
  printf 'NOTE' > "$HOME/.claude/memory/private.md"
}

@test "indexes require explicit project scope, preserve UTF-8 and leave room for profile" {
  python3 -c 'print("✨"*9000)' > CLAUDE.md
  printf 'PROFILE' > .claude/profile.yaml
  run bash "$LOADER" </dev/null
  [[ "$output" != *GLOBAL* && "$output" != *PROJECT* ]]
  printf '{"%s":{"global":true,"project":"known"}}' "$CLAUDE_PROJECT_DIR" > "$HOME/.claude/ats-memory.json"
  bash "$LOADER" </dev/null > context
  python3 -c 's=open("context").read(); assert len(s.encode()) <= 8192 and all(k in s for k in ("GLOBAL","PROJECT","PROFILE","✨","[truncated]")) and "NOTE" not in s'
  export CLAUDE_PROJECT_DIR="$HOME"
  run bash "$LOADER" </dev/null
  [[ "$output" != *GLOBAL* && "$output" != *PROJECT* ]]
}

@test "invalid mapping and linked indexes cannot disclose notes" {
  printf '{"%s":{"project":".."}}' "$CLAUDE_PROJECT_DIR" > "$HOME/.claude/ats-memory.json"
  run bash "$LOADER" </dev/null
  [[ "$output" == *unavailable* ]]
  ln -sf private.md "$HOME/.claude/memory/MEMORY.md"
  printf '{"%s":{"global":true}}' "$CLAUDE_PROJECT_DIR" > "$HOME/.claude/ats-memory.json"
  run bash "$LOADER" </dev/null
  [[ "$output" == *unreadable* && "$output" != *NOTE* ]]
}

@test "standalone memory hook uses physical cwd, stays silent elsewhere and excludes project instructions" {
  local hook="$BATS_TEST_DIRNAME/../../../hooks/lib/session_context.py"
  printf 'INSTRUCTIONS' > CLAUDE.md
  printf '{"%s":{"global":true,"project":"known"}}' "$CLAUDE_PROJECT_DIR" > "$HOME/.claude/ats-memory.json"
  run python3 -I "$hook" --memory-only
  [ "$status" -eq 0 ]
  [[ "$output" == *GLOBAL* && "$output" == *PROJECT* && "$output" != *INSTRUCTIONS* ]]
  cd "$HOME"
  run python3 -I "$hook" --memory-only
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

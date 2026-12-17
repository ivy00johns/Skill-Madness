#!/usr/bin/env bats

setup() {
  HOOK="$BATS_TEST_DIRNAME/../../../hooks/scripts/catalog-sync.sh"
  export CLAUDE_PROJECT_DIR="$BATS_TEST_TMPDIR/project"
  mkdir -p "$CLAUDE_PROJECT_DIR/scripts" "$CLAUDE_PROJECT_DIR/.claude-plugin"
  cd "$CLAUDE_PROJECT_DIR"
  git init -q
  echo '{}' > .claude-plugin/plugin.json
  printf 'touch ran-script\nexit 1\n' > scripts/catalog.sh
  echo staged > README.md
  git add README.md
  echo private >> README.md
}

@test "catalog reminder leaves partially staged edits alone and never executes checkout scripts" {
  run bash "$HOOK" <<< '{"tool_input":{"command":"git commit -m test"}}'
  [ "$status" -eq 0 ]
  [[ "$output" == *"catalog.sh --check"* ]]
  [ ! -e ran-script ]
  [ "$(git show :README.md)" = staged ]
  [ "$(cat README.md)" = $'staged\nprivate' ]
}

@test "catalog reminder ignores command mentions, dry runs, invalid payloads and unrelated files" {
  for payload in '{"command":"echo git commit"}' '{"command":"git commit --dry-run"}' 'invalid'; do
    run bash "$HOOK" <<< "$payload"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
  done
  git rm -q -f --cached README.md
  touch unrelated
  git add unrelated
  run bash "$HOOK" <<< '{"command":"git commit"}'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -e ran-script ]
}

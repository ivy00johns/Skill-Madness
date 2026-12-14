#!/usr/bin/env bash
# andon_ops.sh: keep a self-hosted Andon current, from a clone of its source.
#
#   status                 every piece's version, what main has that the server lacks, live runs
#   pending [n]            merged PRs on main that the server doesn't run yet (newest first)
#   verify <PR>...         is each PR merged, on the server, in the installed desktop app
#   idle                   exit 0 when no run is live on the board (redeploys wait for this)
#   redeploy-server [ref]  ship <ref> (default origin/main) to the server: build, back up, restart, check
#   rebuild-app [ref]      DEV channel: build the desktop app from <ref> and swap it in (--build-only stops before);
#                          a local build doesn't update itself, and the Mac's agent comes with it
#   install-official       OFFICIAL channel: install the latest notarised release, which then updates itself
#   update-server-agent   update the agent on the server's host from its own board, then restart it
#   restart server|server-agent|app
#   logs server|server-agent|app [n]
#
# Flags: --dry-run prints each step instead of running it; --even-if-busy skips the idle check (only when the person
# said so). Settings come from $ANDON_OPS_ENV or ~/.config/andon-ops/ops.env (see ops.env.example); nothing personal
# lives in this file.
set -euo pipefail

CONF=${ANDON_OPS_ENV:-${XDG_CONFIG_HOME:-$HOME/.config}/andon-ops/ops.env}
[[ -f $CONF ]] || { echo "No settings at $CONF. Copy ops.env.example from this skill's scripts/ there and fill it in." >&2; exit 2; }
# shellcheck disable=SC1090
source "$CONF"
: "${ANDON_REPO:?set ANDON_REPO in $CONF}" "${SERVER_SSH:?set SERVER_SSH}" "${SERVER_STACK_DIR:?set SERVER_STACK_DIR}"
GH_REPO=${GH_REPO:-psci-labs/andon}
SERVER_SERVICE=${SERVER_SERVICE:-server}
SERVER_CONTAINER=${SERVER_CONTAINER:-andon-server-1}
SERVER_AGENT_UNIT=${SERVER_AGENT_UNIT:-andon-agent.service}
APP_PATH=${APP_PATH:-/Applications/Andon.app}
APP_KEEP_DIR=${APP_KEEP_DIR:-$HOME/Downloads}
BUILD_WORKTREE=${BUILD_WORKTREE:-${XDG_CACHE_HOME:-$HOME/.cache}/andon-ops/build}  # outside the clone, so no agent reads it as a card workspace
STATE_DIR=${STATE_DIR:-$(dirname "$CONF")}
APP_STAMP=$STATE_DIR/app-build.sha
APP_RELEASE_FEED=${APP_RELEASE_FEED:-}   # the release's desktop/latest.json (the official app's updater reads the same)

DRY=0; BUSY_OK=0; BUILD_ONLY=0; ARGS=()
for a in "$@"; do
  case $a in
    --dry-run) DRY=1 ;; --even-if-busy) BUSY_OK=1 ;; --build-only) BUILD_ONLY=1 ;; *) ARGS+=("$a") ;;
  esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

say() { printf '\033[1m%s\033[0m\n' "$*"; }
run() { if (( DRY )); then printf '  [dry-run] %s\n' "$*"; else "$@"; fi; }
# ssh to the server host, dropping OpenSSH's post-quantum notice.
remote() { ssh -o BatchMode=yes -o ConnectTimeout=10 "$SERVER_SSH" "$@" 2> >(grep -v -E 'post-quantum|store now|openssh.com/pq' >&2); }
rrun() { if (( DRY )); then printf '  [dry-run on server] %s\n' "$*"; else remote "$@"; fi; }

board_url() { andon status 2>/dev/null | grep -Eo 'https?://[^ )]+' | head -1; }
deployed_sha() { remote "grep -o 'main at [0-9a-f]*' $SERVER_STACK_DIR/compose.yaml | head -1 | cut -d' ' -f3"; }
# The commit the board says it was built from (serverCommit in /.well-known/andon.json, set by ANDON_BUILD_COMMIT); the
# compose.yaml marker when the board doesn't say (an older build, or a build without the arg reports "unknown").
served_sha() {
  local c; c=$(curl -s -m 5 "$(board_url)/.well-known/andon.json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("serverCommit") or "")' 2>/dev/null)
  if [[ $c =~ ^[0-9a-f]{7,40}$ ]]; then echo "${c:0:8}"; else deployed_sha; fi
}
fetch_main() { git -C "$ANDON_REPO" fetch -q origin main; }
# Live runs = cards in Working (anywhere) + run sessions on this Mac. A review round or a fix-up run starts while its card
# sits in Review, so the Working column alone misses it; its Claude session lives under the agent's runs/ folder.
working_cards() { andon list -c working --json 2>/dev/null | python3 -c 'import json,sys; d=json.load(sys.stdin); print(len(d if isinstance(d,list) else d.get("cards",[])))'; }
local_runs() { pgrep -f -- "--settings $HOME/.andon/agent/state/runs/" | wc -l | tr -d ' '; }
live_runs() { local w l; w=$(working_cards); l=$(local_runs); [[ -n $w ]] || { echo unknown; return; }; echo $(( w + l )); }

require_idle() {
  (( BUSY_OK )) && { say "Skipping the idle check (--even-if-busy)."; return; }
  local n; n=$(live_runs)
  if [[ $n != 0 ]]; then
    echo "$n run(s) are live ($(working_cards) card(s) in Working, $(local_runs) run session(s) on this Mac). A redeploy or restart now would cut them off." >&2
    echo "Wait for them (andon_ops.sh idle), or pass --even-if-busy if the person said to go ahead anyway." >&2
    exit 3
  fi
}

# The installed app's channel: "official" (notarised release: it updates itself) or "dev" (a local build: it doesn't).
app_version() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP_PATH/Contents/Info.plist" 2>/dev/null || echo none; }
app_channel() {
  [[ -d $APP_PATH ]] || { echo none; return; }
  if spctl -a -vv "$APP_PATH" 2>&1 | grep -q 'Notarized Developer ID'; then echo official; else echo dev; fi
}
# The newest official release's version, from the feed.
feed_version() { [[ -n $APP_RELEASE_FEED ]] && curl -fsS -m 10 "$APP_RELEASE_FEED" | python3 -c 'import json,sys; print(json.load(sys.stdin)["version"])' 2>/dev/null; }
# The commit of the installed dev build, only when the installed app is the one rebuild-app recorded.
app_commit() { [[ $(app_channel) == dev && -f $APP_STAMP ]] && cat "$APP_STAMP" || true; }

# A PR's merge commit, or empty when it isn't merged.
pr_merge_sha() { gh pr view "$1" -R "$GH_REPO" --json state,mergeCommit --jq 'select(.state=="MERGED") | .mergeCommit.oid' 2>/dev/null; }
contains() { [[ -n $2 ]] && git -C "$ANDON_REPO" merge-base --is-ancestor "$1" "$2" 2>/dev/null; }

cmd_status() {
  fetch_main
  local url dep main; url=$(board_url); dep=$(served_sha || true); main=$(git -C "$ANDON_REPO" rev-parse --short=8 origin/main)
  say "Board"
  echo "  url:         ${url:-unknown (andon status printed none)}"
  [[ -n $url ]] && echo "  health:      $(curl -s -m 5 "$url/api/health" || echo 'no answer')"
  [[ -n $url ]] && echo "  serves agent $(curl -s -m 5 "$url/.well-known/andon.json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("agentVersion","?"))' 2>/dev/null || echo '?')"
  say "Server source"
  echo "  deployed:    ${dep:-unknown}   origin/main: $main"
  if [[ -n $dep ]]; then
    local behind; behind=$(git -C "$ANDON_REPO" rev-list --count "$dep"..origin/main)
    echo "  behind main: $behind commit(s)"
    (( behind )) && git -C "$ANDON_REPO" diff --stat "$dep" origin/main -- db/migrations | tail -1 | sed 's/^/  migrations:  /'
  fi
  say "Agents"
  echo "  this Mac:    $(andon version 2>&1 | head -1)"
  echo "  server host: $(remote 'PATH=$HOME/.local/bin:$PATH andon version 2>&1 | head -1; systemctl --user is-active '"$SERVER_AGENT_UNIT" | paste -sd' ' -)"
  say "Desktop app"
  local ch latest commit; ch=$(app_channel); latest=$(feed_version || true); commit=$(app_commit)
  echo "  installed:   $(app_version), $ch channel$( [[ -n $commit ]] && echo ", local build of ${commit:0:8}" )"
  echo "  release:     ${latest:-unknown (set APP_RELEASE_FEED)}"
  case $ch in
    dev) echo "  note:        a local build doesn't update itself, and the Mac's agent is the one inside it; andon_ops.sh install-official returns to releases" ;;
    official) [[ -n $latest && $latest != "$(app_version)" ]] && echo "  note:        release $latest is out; the app installs it from Andon › Check for Updates…" ;;
  esac
  say "Live runs"
  echo "  in Working:  $(working_cards)   run sessions on this Mac: $(local_runs)"
}

cmd_pending() {
  fetch_main
  local dep n=${1:-30}; dep=$(served_sha)
  say "On origin/main but not on the server ($dep..origin/main):"
  git -C "$ANDON_REPO" log --format='  %h %s' "$dep"..origin/main | head -n "$n"
}

cmd_verify() {
  (( $# )) || { echo "usage: andon_ops.sh verify <PR number>..." >&2; exit 2; }
  fetch_main
  local dep app; dep=$(served_sha); app=$(app_commit)
  printf '%-7s %-10s %-12s %-14s %s\n' PR merged server desktop-app title
  for pr in "$@"; do
    pr=${pr#\#}
    local sha title; sha=$(pr_merge_sha "$pr"); title=$(gh pr view "$pr" -R "$GH_REPO" --json title --jq .title 2>/dev/null | cut -c1-60)
    if [[ -z $sha ]]; then printf '%-7s %-10s %-12s %-14s %s\n' "#$pr" no - - "$title"; continue; fi
    local s=no a=unknown
    contains "$sha" "$dep" && s=yes
    [[ -n $app ]] && { contains "$sha" "$app" && a=yes || a=no; }
    printf '%-7s %-10s %-12s %-14s %s\n' "#$pr" "${sha:0:8}" "$s" "$a" "$title"
  done
  [[ -z $app ]] && echo "desktop-app 'unknown': the installed app is $(app_channel) $(app_version) and no commit is recorded for it (only rebuild-app records one)."
  return 0
}

cmd_idle() { local n; n=$(live_runs); echo "$(working_cards) card(s) in Working, $(local_runs) run session(s) on this Mac"; [[ $n == 0 ]]; }

cmd_redeploy_server() {
  local ref=${1:-origin/main}
  fetch_main
  local new old ts; new=$(git -C "$ANDON_REPO" rev-parse --short=8 "$ref"); old=$(deployed_sha); ts=$(date +%Y%m%d-%H%M)
  [[ $new == "$old" ]] && { say "The server already runs $new."; return; }
  say "Redeploy the server: $old -> $new ($(git -C "$ANDON_REPO" rev-list --count "$old".."$new") commits)"
  require_idle
  local d=$SERVER_STACK_DIR
  say "1/6 Keep the old source as src-$old"
  rrun "cd $d && test ! -e src-$old && mv src src-$old && mkdir src && cp compose.yaml compose.yaml.$old"
  say "2/6 Ship $new"
  if (( DRY )); then echo "  [dry-run] git archive $new | ssh … tar -x into $d/src"
  else git -C "$ANDON_REPO" archive "$new" | remote "cd $d/src && tar -xf -"; fi
  # The agent's version comes from the commit (scripts/agent-version.ts, #1345), but the shipped source has no .git: work
  # it out here from $new's own version.ts and pass it to the build, or the board serves 0.0.0-dev and no machine updates.
  local ver="" vdir; vdir=$(mktemp -d)
  if git -C "$ANDON_REPO" show "$new:packages/shared/src/version.ts" > "$vdir/version.ts" 2>/dev/null; then
    ver=$(node -e "import(process.argv[1]).then(m=>{if(m.agentVersionAt)console.log(m.agentVersionAt(Number(process.argv[2])))})" "$vdir/version.ts" "$(git -C "$ANDON_REPO" log -1 --format=%ct "$new")" 2>/dev/null)
  fi
  rm -rf "$vdir"
  say "3/6 Build the image (the old server keeps serving), agent ${ver:-version from the source}"
  # The marker moves only once the build succeeded, so `deployed` never names a source that didn't build.
  rrun "cd $d && { docker compose build --build-arg ANDON_BUILD_COMMIT=$(git -C "$ANDON_REPO" rev-parse "$new") ${ver:+--build-arg ANDON_AGENT_VERSION=$ver} $SERVER_SERVICE > build-$new.log 2>&1 || { tail -30 build-$new.log; exit 1; }; } && sed -i 's/(main at $old)/(main at $new)/' compose.yaml"
  say "4/6 Back up the database"
  rrun "cd $d && docker compose exec -T db pg_dumpall -U postgres | gzip > backup-before-$new-$ts.sql.gz && zcat backup-before-$new-$ts.sql.gz | tail -3 | grep -q 'dump complete' && echo '  backup-before-$new-$ts.sql.gz complete'"
  say "5/6 Restart on the new image"
  rrun "cd $d && docker compose up -d $SERVER_SERVICE && for i in \$(seq 1 40); do s=\$(docker inspect -f '{{.State.Health.Status}}' $SERVER_CONTAINER); [ \"\$s\" = healthy ] && echo '  healthy' && exit 0; sleep 3; done; echo '  not healthy after 2 min' >&2; docker compose logs --since 3m $SERVER_SERVICE | tail -40; exit 1"
  say "6/6 What it did at start"
  rrun "cd $d && docker compose logs --since 3m $SERVER_SERVICE | grep -iE 'applying|error|listening' | tail -20"
  (( DRY )) || cmd_status
  echo "The board now serves agent $(curl -s -m 5 "$(board_url)/.well-known/andon.json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("agentVersion","?"))' 2>/dev/null). If the server host's agent is older: andon_ops.sh update-server-agent"
}

cmd_update_server_agent() {
  # The server's host can't reach its own public board URL, so its self-update fails ("fetch failed"). Point boardUrl at
  # the local server for one `andon update --trust-board`, then put it back. The config is copied first.
  say "Update the agent on the server host from its own board"
  require_idle
  rrun 'set -e; C=$HOME/.config/andon/config.json; cp "$C" "$C.bak-$(date +%Y%m%d-%H%M)"
    export PATH=$HOME/.local/bin:$PATH
    orig=$(node -e "console.log(require(process.argv[1]).boardUrl)" "$C")
    node -e "const f=process.argv[1],c=require(f);c.boardUrl=\"http://127.0.0.1:8787\";require(\"fs\").writeFileSync(f,JSON.stringify(c,null,2))" "$C"
    andon update --trust-board || rc=$?
    node -e "const f=process.argv[1],c=require(f);c.boardUrl=process.argv[2];require(\"fs\").writeFileSync(f,JSON.stringify(c,null,2))" "$C" "$orig"
    [ -z "${rc:-}" ] || exit $rc'
  rrun "systemctl --user restart $SERVER_AGENT_UNIT && sleep 3 && PATH=\$HOME/.local/bin:\$PATH andon version && PATH=\$HOME/.local/bin:\$PATH andon doctor | tail -5"
}

quit_app() {
  run osascript -e 'tell application id "app.andon.desktop" to quit' || true
  (( DRY )) && return
  sleep 3
  # The app's agent, its local server and their Postgres can outlive the window.
  pkill -TERM -f "$APP_PATH/Contents/Resources/local/board/agent/andon-.*\.mjs agent" || true
  pkill -TERM -f "$APP_PATH/Contents/Resources/local/server.mjs" || true
  if [[ -f $HOME/.andon/pg/postmaster.pid ]]; then
    kill -INT "$(head -1 "$HOME/.andon/pg/postmaster.pid")" 2>/dev/null || true
    for _ in $(seq 1 20); do [[ -f $HOME/.andon/pg/postmaster.pid ]] || break; sleep 1; done
  fi
}

# The process agent.pid names is this app's agent daemon (a reused pid or an empty file is not).
app_agent_running() {
  local pid; pid=$(tr -d '[:space:]' < "$HOME/.andon/agent.pid" 2>/dev/null)
  [[ -n $pid ]] && ps -o command= -p "$pid" 2>/dev/null | grep -Eq '/agent/andon-[^ ]*\.mjs agent'
}

# Start this Mac's agent after the app opens. A quit leaves agent.pid empty, which the app reads as "stopped on
# purpose": its launch starts only the local server and its watchdog never revives an agent stopped that way, so
# without this the Mac stays offline (its card deletions sit at "Deletion pending"). The app's own `up` step starts
# only what isn't running, the same call its watchdog makes.
ensure_app_agent() {
  local L=$APP_PATH/Contents/Resources/local
  if (( DRY )); then echo "  [dry-run] start the app's agent unless it runs: ANDON_UP_BUNDLE=$L node server.mjs up --no-browser"; return; fi
  for _ in $(seq 1 30); do [[ -s $HOME/.andon/server.pid ]] && break; sleep 2; done
  for _ in $(seq 1 5); do app_agent_running && return; sleep 2; done
  say "Start this Mac's agent (the app leaves it stopped after a quit)"
  ( cd "$L" && ANDON_UP_BUNDLE="$L" PATH="$HOME/.local/bin:$PATH" "$L/bin/node" server.mjs up --no-browser 2>&1 | tail -2 )
  for _ in $(seq 1 15); do app_agent_running && break; sleep 2; done
  app_agent_running || { echo "This Mac's agent didn't start; see $HOME/.andon/agent.log" >&2; return 1; }
}

cmd_rebuild_app() {
  local ref=${1:-origin/main}
  fetch_main
  local sha; sha=$(git -C "$ANDON_REPO" rev-parse "$ref")
  say "Build the desktop app at ${sha:0:8}"
  if [[ -d $BUILD_WORKTREE ]]; then run git -C "$BUILD_WORKTREE" checkout -q --detach "$sha"
  else run git -C "$ANDON_REPO" worktree add -q --detach "$BUILD_WORKTREE" "$sha"; fi
  run bash -c "cd '$BUILD_WORKTREE' && pnpm install --frozen-lockfile >/dev/null"
  # macOS 27 needs a newer Rust than the default toolchain for this build (phf_macros E0463); set RUST_TOOLCHAIN in ops.env.
  local log=$STATE_DIR/app-build-${sha:0:8}.log
  if (( ! DRY )); then
    ( cd "$BUILD_WORKTREE/apps/desktop" && RUSTUP_TOOLCHAIN=${RUST_TOOLCHAIN:-} pnpm build:app:local ) > "$log" 2>&1 || {
      # The bundle step can fail on a busy disk image after the .app is already built.
      grep -Eo 'couldn.t unmount "disk[0-9]+"' "$log" | grep -Eo 'disk[0-9]+' | while read -r dk; do hdiutil detach "/dev/$dk" || true; done || true  # no match is the usual case: go on to print the log
      grep -q 'Resource busy' "$log" || { tail -30 "$log"; exit 1; }
    }
    git -C "$BUILD_WORKTREE" checkout -q -- apps/desktop/src-tauri/local/README.md 2>/dev/null || true
  else echo "  [dry-run] RUSTUP_TOOLCHAIN=${RUST_TOOLCHAIN:-} pnpm build:app:local > $log"; fi
  local built=$BUILD_WORKTREE/apps/desktop/src-tauri/target/release/bundle/macos/Andon.app
  (( DRY )) || [[ -d $built ]] || { echo "No app at $built; see $log" >&2; exit 1; }
  echo "  built: $built"
  (( BUILD_ONLY )) && return
  [[ $(app_channel) == official ]] && say "This leaves the official channel: the build doesn't update itself. install-official comes back."
  swap_app "$built" "$sha"
  echo "Dev channel at ${sha:0:8}. Releases won't reach this Mac until andon_ops.sh install-official."
}

# Put <app> in APP_PATH: wait for idle, quit the old one and what it started, keep it in APP_KEEP_DIR, copy, open, check.
# <commit> is recorded for verify (dev builds); empty clears the record (a release).
swap_app() {
  local src=$1 commit=${2:-}
  require_idle
  say "Swap it into $APP_PATH (the old one is kept in $APP_KEEP_DIR)"
  local keep; keep="$APP_KEEP_DIR/Andon $(app_version) $(app_channel) (replaced $(date +%Y%m%d-%H%M)).app"
  quit_app
  [[ -d $APP_PATH ]] && run mv "$APP_PATH" "$keep"
  run ditto "$src" "$APP_PATH"
  if (( ! DRY )); then if [[ -n $commit ]]; then echo "$commit" > "$APP_STAMP"; else rm -f "$APP_STAMP"; fi; fi
  run open -a "$APP_PATH"
  ensure_app_agent
  (( DRY )) && return
  for _ in $(seq 1 30); do andon status >/dev/null 2>&1 && break; sleep 2; done
  andon status; andon doctor | grep -E 'hook endpoint|problem'
}

cmd_install_official() {
  [[ -n $APP_RELEASE_FEED ]] || { echo "Set APP_RELEASE_FEED in $CONF (the release's desktop/latest.json)." >&2; exit 2; }
  local plat=darwin-aarch64; [[ $(uname -m) == arm64 ]] || plat=darwin-x86_64
  local feed ver url base file sums tmp
  feed=$(curl -fsS -m 15 "$APP_RELEASE_FEED")
  ver=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["version"])' "$feed")
  url=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["platforms"][sys.argv[2]]["url"])' "$feed" "$plat")
  base=${url%/*}; file=${url##*/}
  if [[ $(app_channel) == official && $(app_version) == "$ver" ]]; then say "The official $ver is already installed; it updates itself."; return; fi
  say "Install the official Andon $ver ($file)"
  if (( DRY )); then echo "  [dry-run] download $url, check it against $base/SHA256SUMS, check it's notarised"; swap_app "<unpacked $file>"; return; fi
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/andon-official.XXXXXX")
  curl -fsS -m 600 -o "$tmp/$file" "$url"
  sums=$(curl -fsS -m 15 "$base/SHA256SUMS" | awk -v f="$file" '$2==f {print $1}')
  [[ -n $sums && $(shasum -a 256 "$tmp/$file" | cut -d' ' -f1) == "$sums" ]] || { echo "SHA-256 of $file doesn't match the release's SHA256SUMS; nothing installed." >&2; exit 1; }
  tar -xzf "$tmp/$file" -C "$tmp"
  spctl -a -vv "$tmp/Andon.app" 2>&1 | grep -q 'Notarized Developer ID' || { echo "The downloaded app isn't notarised; nothing installed." >&2; exit 1; }
  echo "  checked: SHA-256 matches, notarised"
  swap_app "$tmp/Andon.app" ""
  echo "Official channel, $ver: the app updates itself from now on (Andon › Check for Updates… to check now)."
}

cmd_restart() {
  case ${1:-} in
    server) require_idle; rrun "cd $SERVER_STACK_DIR && docker compose restart $SERVER_SERVICE && docker compose ps $SERVER_SERVICE" ;;
    server-agent) require_idle; rrun "systemctl --user restart $SERVER_AGENT_UNIT && systemctl --user is-active $SERVER_AGENT_UNIT" ;;
    app) require_idle; quit_app; run open -a "$APP_PATH"; ensure_app_agent; (( DRY )) || { andon status; andon doctor | grep -E 'hook endpoint|problem'; } ;;
    *) echo "usage: andon_ops.sh restart server|server-agent|app" >&2; exit 2 ;;
  esac
}

cmd_logs() {
  local n=${2:-80}
  case ${1:-} in
    server) remote "cd $SERVER_STACK_DIR && docker compose logs --tail $n $SERVER_SERVICE" ;;
    server-agent) remote "journalctl --user -u $SERVER_AGENT_UNIT -n $n --no-pager" ;;
    app) tail -n "$n" "$HOME/.andon/agent.log" "$HOME/.andon/server.log" 2>/dev/null ;;
    *) echo "usage: andon_ops.sh logs server|server-agent|app [lines]" >&2; exit 2 ;;
  esac
}

cmd=${1:-status}; shift || true
case $cmd in
  status) cmd_status ;;
  pending) cmd_pending "$@" ;;
  verify) cmd_verify "$@" ;;
  idle) cmd_idle ;;
  redeploy-server) cmd_redeploy_server "$@" ;;
  rebuild-app) cmd_rebuild_app "$@" ;;
  install-official) cmd_install_official ;;
  update-server-agent) cmd_update_server_agent ;;
  restart) cmd_restart "$@" ;;
  logs) cmd_logs "$@" ;;
  -h|--help|help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) echo "unknown command: $cmd (andon_ops.sh help)" >&2; exit 2 ;;
esac

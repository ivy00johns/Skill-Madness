# Keep a self-hosted Andon current: rebuild, redeploy, restart, verify

For a person who runs their own board from a clone of Andon's source: a server on a host they reach over ssh, Docker
Compose there, the desktop app on their Mac. When they say "rebuild", "redeploy", "restart", "update the NAS", "is
#722 live?" or "did the merges land?", run `scripts/andon_ops.sh`. It holds the order that works, so the job is one
command, not a session of retyping it. Do the work and report the result. Handing the person a command to run is the
failure this page exists to stop.

Settings (ssh target, stack folder, clone, Rust toolchain) live in `~/.config/andon-ops/ops.env`, outside every
repository; `scripts/ops.env.example` lists them. If that file is missing, build it from what you can check
(`andon status` for the board, `ssh <host> ls <dir>` for the stack), show it to the person, and write it on a yes.

## What to run for what they said

| They said | Run | Changes things? |
| --- | --- | --- |
| "what's deployed", "are we current", "status" | `andon_ops.sh status` | no |
| "what's merged but not live" | `andon_ops.sh pending` | no |
| "is #722 live", "verify the merges" | `andon_ops.sh verify 722 717 …` | no |
| "redeploy", "update the NAS/server", "ship main" | `andon_ops.sh redeploy-server [ref]` | yes: waits for idle |
| "rebuild the app", "test main in the app" | `andon_ops.sh rebuild-app [ref]` (`--build-only` stops before swapping) | yes: waits for idle; leaves the official channel |
| "back to the real app", "install the release", "turn updates back on" | `andon_ops.sh install-official` | yes: waits for idle |
| the server host's agent is behind the board | `andon_ops.sh update-server-agent` | yes: waits for idle |
| "restart X" | `andon_ops.sh restart server\|server-agent\|app` | yes: waits for idle |
| "why is it broken" | `status`, then `logs server\|server-agent\|app`, then the table below | no |

Being asked to rebuild, redeploy or restart is the yes for that command. Add `--dry-run` first when the request is
vague about which piece. "Update everything" means `redeploy-server`, then `update-server-agent` if `status` shows its
agent behind, then `rebuild-app`, then `status` and `verify` for the PRs they care about.

## The desktop app has two channels and one slot

| Channel | What it is | Updates | The Mac's agent |
| --- | --- | --- | --- |
| **official** (the default) | the notarised release from the update feed (`APP_RELEASE_FEED`) | by itself, at launch and every six hours | the release's |
| **dev** | `rebuild-app`'s local build of a main commit, ad hoc signed | never: a local build has no updater | whatever that commit carries |

Both are `/Applications/Andon.app` with the same bundle id, the same `~/.andon` data and the same machine enrollment,
so only one can be installed and running. A second "Andon Dev" app beside it would be a second agent claiming the same
machine. `status` says which channel is installed. `verify` can name the commit only for a dev build.

- Stay on **official** unless the person wants to try something merged but not released. Releases lag main, so a fix
  that's on the server can be missing from an official app; that's the reason to take dev.
- Going to **dev** says so when it happens, and every `status` repeats it, so a forgotten dev build can't strand the
  Mac on an old agent.
- `install-official` downloads the release's `.app.tar.gz` named in the feed, checks its SHA-256 against the
  release's `SHA256SUMS` and that macOS accepts it as notarised, then swaps it in like a rebuild (old app kept in
  `~/Downloads`, commit record cleared). From then on the app updates itself.
- When the release catches up with the dev build's fixes, go back to official.

## Runs come first

Every command that changes something checks the board first (`andon_ops.sh idle`: no card in Working). A redeploy or
an app restart mid-run cuts the run off, and that cost the person hours before. When it refuses, say which cards are
working and offer to wait. `--even-if-busy` is only for when the person said to go ahead anyway.

## What each one does, so you can tell where it stopped

- **redeploy-server**: moves `src` to `src-<old>` and copies `compose.yaml`; ships `git archive <ref>` into a fresh
  `src` (the stack's `src` is an export, not a clone, so `git pull` there does nothing); builds the image while the old
  server keeps serving; changes the `(main at <sha>)` marker in `compose.yaml` only after a good build; takes a
  `pg_dumpall` backup and checks it ends in "dump complete"; `docker compose up -d` and waits for healthy; prints the
  migrations it applied. The old source, compose file, build log and backup stay on the host. Never delete them
  unasked. To roll back: `redeploy-server <old sha>`, or move `src-<old>` back and `docker compose up -d --build`.
- **rebuild-app**: builds in a detached worktree under `~/.cache/andon-ops/build` with `pnpm build:app:local`; quits
  the app, stops its leftover agent, server and Postgres; moves the old app to `~/Downloads` (kept, never deleted);
  copies the new one into `/Applications`; records the commit in `~/.config/andon-ops/app-build.sha` so `verify` can
  say whether a PR is in the app; opens it, starts its agent, and runs `andon status` and `andon doctor`. The Mac's
  `andon` is the agent inside the app, so this is also how the Mac's agent updates: `andon update` refuses there by
  design.
- **Starting the agent after the app opens** (`rebuild-app`, `install-official`, `restart app`): a quit leaves
  `~/.andon/agent.pid` empty, and the app reads an empty pid file as "stopped on purpose". Its launch starts only the
  local server, and its watchdog never revives an agent stopped that way. Without this step the Mac stays offline:
  its cards' worktree deletions sit at "Deletion pending" with no action to take. The script runs the app's own `up`
  step (`ANDON_UP_BUNDLE=<app>/Contents/Resources/local node server.mjs up --no-browser`), which starts only what
  isn't running, then waits for the agent's process.
- **update-server-agent**: the host can't reach its own public board URL, so its daily update fails with "fetch
  failed". This backs up the agent config, points `boardUrl` at `http://127.0.0.1:8787` for one
  `andon update --trust-board`, puts the URL back, restarts the unit and runs `andon doctor`.
- **verify**: a PR is live on the server when its merge commit is an ancestor of the commit the board reports it was
  built from (`serverCommit` in `/.well-known/andon.json`; the deployed marker when the board reports none), and in the app
  when it is an ancestor of the recorded app build. An app installed some other way (a signed DMG) shows `unknown`.

## Troubleshooting

| Symptom | Likely cause | Check, then fix |
| --- | --- | --- |
| Mac's agent says "fetch failed" / ENOTFOUND | Tailscale stopped on the Mac | `tailscale status`; start Tailscale |
| `ssh` says "Host key verification failed" | an alias or user that isn't the one in ops.env | use `SERVER_SSH` exactly; on the LAN address with 1Password's agent in the way add `-o IdentityAgent=none -o IdentitiesOnly=yes -i <key>` |
| server not healthy after a redeploy | a migration or startup error | `logs server 200`; roll back as above and put a card on the board |
| app build fails with `E0463 … phf_macros` | Rust too old for this macOS | set `RUST_TOOLCHAIN` in ops.env to the newer installed toolchain (leave rustup's default alone) |
| build exits 1 with `hdiutil: couldn't unmount "diskN"` | a busy DMG step after the `.app` built | the script detaches it and carries on; rerun with `--build-only` if not |
| app won't start after a quit, "port in use" | the app's Postgres or server outlived it | `restart app` stops them first |
| app open but the Mac offline ("0 online", "Deletion pending on <Mac>", doctor ✗ agent hook endpoint) | `agent.pid` is empty after a quit, so the app won't start or revive its agent | `restart app` (it starts the agent); by hand, the app's `up` step above |
| agent on the server host down after a reboot | its OS starts no systemd user manager until someone logs in | log in over ssh once, then `restart server-agent` |
| board answers health but pages hang | a wedged server | `logs server`, then `restart server` |

Don't run `pnpm andon:up` on the Mac for this setup. It starts the old local server beside the real one.

## Gaps to report, not work around

- Anything Andon's own CLI should do (restart its service, report versions everywhere) belongs on the board as a card,
  not in this script.

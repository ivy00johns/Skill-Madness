# vendor/design-studio

Third-party design skills that `skills/workflows/design-studio` routes to, kept in their
upstream layout so their relative links and scripts still work. Source: 40 repos reviewed on
2026-12-15; 15 of them ship agent skills and are vendored here. The other 25 are fonts, color
tools, icon sets and component registries with no skill; the router's
`references/catalog.md` covers them.

| File | Purpose |
|---|---|
| `skills.tsv` | Every vendored skill: name, tier, path under `upstream/`, license |
| `sources.tsv` | Repo, pinned commit and the paths copied from it |
| `upstream/` | The copied files (gitignored; restore with `fetch.sh`) |
| `fetch.sh` | Restore pinned copies, or `--latest` to update and re-pin |
| `link.sh` | Link the active skills into `~/.agents/skills`, `~/.codex/skills`, `~/.claude/skills` and `~/.hermes/skills/design` |

## Tiers

- **active** (16 + the router): linked into every agent, so they load by name.
- **library** (34): not linked, to keep each agent's skill list short. The router names them
  and reads their `SKILL.md` from `upstream/` when a task needs one. Promote one by changing
  its tier in `skills.tsv` and re-running `link.sh`.
- **excluded**: `web-clone` (site-cloning method). Not linked and not routed to.

`upstream/nexu-io_motion-anything/recipes/` holds ~190 recipe folders that also carry a
`SKILL.md`. They are recipes for the `motion-anything` router, not skills: never point a
skill scanner at `upstream/` itself.

## Review notes (2026-12-15)

Scanned every vendored `SKILL.md` and reference for install hooks, credential access,
piped installers and instructions aimed at the agent outside the skill's job; none found.
Network and money touchpoints:

- `scroll-craft/scripts/kie.mjs` generates images through kie.ai with `KIE_AI_API_KEY`.
- `talking-head-b-roll/scripts/transcribe.mjs` can send audio to ElevenLabs with `ELEVENLABS_API_KEY`.
- `cozyclay-*` run the CozyClay npm CLI, which sends anonymous usage counts (`cclay telemetry off`).
- `beui` uses beUI's public MCP/registry; `beui-pro` (paid) was not vendored.
- `ss-learn` writes lessons locally; sharing is a separate opt-in step.
- `styleseed` runs a read-only update check against its upstream on first use in a session and
  may recommend `/styleseed update`. Update with `fetch.sh --latest` instead, so the pin and
  `upstream.prev/` stay in step.
- `lobe-icons` suggests re-downloading itself with `curl` from lobehub.com; don't, for the same
  reason. Its `reference/providers.md` was not vendored; the skill links to it online.
- `animate` asks for `npm i -g playwright` plus ffmpeg; it checks first and stops with the install command if one is missing.

Licenses: MIT except takumi and motion-anything (Apache-2.0), CozyClay (AGPL-3.0) and
world-traditional-colors (GPL-3.0). Each repo's license file is kept beside its files.

## Updating

```bash
vendor/design-studio/fetch.sh --latest   # pulls, re-pins, keeps upstream.prev/
diff -rq vendor/design-studio/upstream.prev vendor/design-studio/upstream
vendor/design-studio/link.sh
```

A repo that adds a new skill needs a line in `skills.tsv`.

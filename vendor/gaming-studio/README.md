# vendor/gaming-studio

Third-party game-development skills that `skills/workflows/gaming-studio` routes to, kept in
their upstream layout so their relative links and scripts still work. Source: 20 repos
reviewed on 2026-12-16; 6 of them ship agent skills and are vendored here. The other 14 are
engines, editors, generators, MCP servers and resource lists with no skill; the router's
`references/catalog.md` covers them with install lines.

| File | Purpose |
|---|---|
| `skills.tsv` | Every vendored skill: name, tier, path under `upstream/`, license |
| `sources.tsv` | Repo, pinned commit and the paths copied from it |
| `upstream/` | The copied files (gitignored, about 8 MB; restore with `fetch.sh`) |
| `fetch.sh` | Restore pinned copies, or `--latest` to update and re-pin |
| `link.sh` | Link the active skills into `~/.agents/skills`, `~/.codex/skills`, `~/.claude/skills` and `~/.hermes/skills/gaming` |

## Tiers

- **active** (9 + the router): linked into every agent, so they load by name: `game-loop`,
  `prototype-fast`, `game-feel`, `game-visuals`, `create-game-assets`, `web-game-playtest`,
  `threejs-game-director`, `phaser4-core`, `blender-core`.
- **library** (147): not linked, to keep each agent's skill list short. The router names them
  and reads their `SKILL.md` from `upstream/` when a task needs one. Several have generic
  names (`router`, `scenes`, `tweens`, `cameras`, `animations`) that would crowd or collide in
  a global list; promote one only after checking the name is free, by changing its tier in
  `skills.tsv` and re-running `link.sh`.
- **template** (78): Claude-Code-Game-Studios' skills. They inline-run that repo's
  `hooks/yaml-helper.sh` and read its `.claude/docs/`, `project.yaml` and agent roster, so
  they fail outside a project started from that repo. Vendored to read for method; never
  linked. Names such as `code-review`, `help`, `start`, `settings` and `ux-review` would also
  shadow existing skills.

Not vendored: unity-mcp's `mcp-source` (switches the package source for the repo's own
contributors) and its duplicate `.claude/skills/unity-mcp-skill`.

## Review notes (2026-12-16)

Scanned every vendored `SKILL.md`, reference and script for install hooks, piped installers,
credential reads and instructions aimed at the agent outside the skill's job; none found.
Scripts only call local tools (Blender, Godot, `lipo`, `wslpath`) except these network and
money touchpoints, all opt-in:

- `threejs-3d-generator` calls Tripo (`openapi.tripo3d.ai`, `TRIPO_API_KEY`);
  `threejs-image-generator` calls Gemini (`GEMINI_API_KEY`); `threejs-audio-generator` calls
  ElevenLabs (`api.elevenlabs.io`, `ELEVENLABS_API_KEY`). Its key probe script sources
  `~/.zshrc`/`~/.bashrc` to report each key as SET or MISSING; it prints no values.
- `itch-publish` uploads with butler (`BUTLER_API_KEY`); `steam-publish` uses steamcmd with
  the user's Steam login.
- `blender-core/scripts/run_in_blender.py` runs Blender headless as a subprocess; paths in the
  skill are relative to `upstream/EL4CTEO_blender-skills/`.
- `unity-mcp-orchestrator` and `blender-to-unity` need the Unity MCP (and for the latter the
  Blender MCP) server installed; neither is installed by these files.

MCP servers in the catalog (godot-mcp, unity-mcp, mcp-for-blender) are never installed by
`link.sh`. mcp-for-blender's `execute_blender_code` runs arbitrary Python in Blender, its
premium generators bill an account, and it has telemetry controls documented in its README.

Licenses: MIT except awesome-gamedev-agent-skills (Apache-2.0). Each repo's license file is
kept beside its files.

## Updating

```bash
vendor/gaming-studio/fetch.sh --latest   # pulls, re-pins, keeps upstream.prev/
diff -rq vendor/gaming-studio/upstream.prev vendor/gaming-studio/upstream
vendor/gaming-studio/link.sh
```

A repo that adds a new skill needs a line in `skills.tsv`. These repos move fast (several
pushed today); re-read changed `SKILL.md` files before re-linking.

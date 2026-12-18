# Studio catalog: the 20 source repos

Tier: **active** = vendored skill installed globally; **library** = vendored skill, read on
demand from `$GSTUDIO/skills.tsv`; **template** = vendored for reference, runs only inside a
project started from its repo; **mcp** = MCP server, install on request; **resource** = no
skill, use the engine, tool or list directly. Licenses and commits were read from each repo on
2026-12-16; re-check before shipping commercial work.

## Agent skills (vendored)

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 1 | Donchitos/Claude-Code-Game-Studios | A whole studio as a Claude Code project: 49 agents, 78 skills (GDDs, ADRs, sprints, gates, QA, release), hooks and docs | template | MIT | Start a project from it: clone the repo as the game's root, then `/start`. Its skills need its `hooks/`, `.claude/docs/` and `project.yaml` |
| 2 | gamedev-skills/awesome-gamedev-agent-skills | 82 skills + a router: Godot, Unity, Unreal, Bevy, Phaser, PixiJS, three.js, Defold, LÖVE, pygame, Ebitengine, Roblox, genres, disciplines, Game Loop, publishing | active: `game-loop`, `prototype-fast`, `game-feel`, `game-visuals`, `create-game-assets`, `web-game-playtest`; library: the rest | Apache-2.0 | Scripts are Python/Go/GDScript helpers; `itch-publish` needs `BUTLER_API_KEY` |
| 7 | phaserjs/phaser | Official Phaser 4 skills (33) in the engine repo | active `phaser4-core`; library: the other 32 | MIT | `npm install phaser`; skills target Phaser 4.3 |
| 10 | majidmanzarpour/threejs-game-skills | Director + 9 skills for polished three.js browser games, with asset generation | active `threejs-game-director`; library: the 9 `threejs-*` | MIT | 3D gen needs `TRIPO_API_KEY`, images `GEMINI_API_KEY`, audio `ELEVENLABS_API_KEY`; all opt-in |
| 13 | EL4CTEO/blender-skills | 28 Blender 5.2/5.3 skills: modeling, UVs, PBR, baking, rigging, animation, export, QA | active `blender-core`; library: the 27 `blender-*` | MIT | Runs bpy headless (`python skills/blender-core/scripts/run_in_blender.py` from the repo folder under `upstream/`) or over mcp-for-blender |
| 3 | CoplayDev/unity-mcp | Unity Editor over MCP, plus its skills | mcp; library `unity-mcp-orchestrator`, `blender-to-unity` | MIT | Unity Package Manager, Add from git URL: `https://github.com/CoplayDev/unity-mcp.git?path=/MCPForUnity#main` (or `openupm add com.coplaydev.unity-mcp`), then Window, MCP for Unity, Configure All Detected Clients. Needs Unity 2021.3+ and `uv` |

## MCP servers (no skill)

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 4 | Coding-Solo/godot-mcp | Launch the Godot editor, run projects, read debug output (`launch_editor`, `run_project`, `get_debug_output`, `stop_project`) | mcp | MIT | `claude mcp add godot -- npx @coding-solo/godot-mcp` (add `-e GODOT_PATH=/path/to/godot` if Godot isn't on PATH). Node 18+ |
| 5 | ahujasid/mcp-for-blender | Control a live Blender: run Python, look at the viewport, Poly Haven/Sketchfab assets, generated models | mcp | GPL-3.0 | `uvx mcp-for-blender setup` (adds a `blender` entry to detected clients, backs up configs) or `claude mcp add blender uvx mcp-for-blender`. `execute_blender_code` runs arbitrary Python; premium generators cost money; has telemetry controls |

## Engines and frameworks

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 6 | godotengine/godot | 2D/3D engine, GDScript and C# | resource | MIT | godotengine.org/download or `brew install --cask godot`; headless tests with `godot --headless` |
| 8 | bevyengine/bevy | Data-driven ECS engine in Rust | resource | MIT or Apache-2.0 | `cargo add bevy`; skill `bevy-ecs` (library) |
| 9 | mrdoob/three.js | 3D in the browser | resource | MIT | `npm install three`; skills via row 10 and `threejs-*` from row 2 |

## Level editors

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 14 | mapeditor/tiled | General tile and object map editor; TMX/TMJ export | resource | Editor GPL-2.0+, libtiled BSD | mapeditor.org or `brew install --cask tiled`; Phaser `load.tilemapTiledJSON`; maps you make are yours |
| 15 | deepnight/ldtk | 2D level editor with auto-layers and typed entities; JSON format | resource | MIT | ldtk.io or GitHub releases; engine importers are community projects (Bevy: `bevy_ecs_ldtk`), so check one exists for your engine version before choosing LDtk; the JSON is simple enough to parse directly |

## Asset generation

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 11 | Comfy-Org/ComfyUI | Node-graph diffusion pipelines for sprites, textures, concept art | resource | GPL-3.0 (tool) | Desktop app from comfy.org or `git clone` + `pip install -r requirements.txt`; output follows the model's license. Wants a GPU |
| 12 | microsoft/TRELLIS.2 | Image-to-3D textured meshes | resource | MIT (check model weights' terms) | Needs Linux, an NVIDIA GPU with 24 GB+, CUDA 12.4, conda; `. ./setup.sh --new-env ...` per its README. Not runnable on a Mac |
| 20 | chr15m/jsfxr | Retro sound-effect generator, app and JS library | resource | Unlicense | `npm i jsfxr`; design at sfxr.me and keep the parameters in code |

## Resource lists

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 16 | Yuan-ManX/ai-game-devtools | Index of AI tools for games: LLMs, world models, image, texture, 3D, animation, audio | resource | MIT | Look up a generator before picking one; check each tool's own license |
| 17 | ellisonleao/magictools | Long list of gamedev tools, engines, art and audio resources (includes Kenney) | resource | MIT | Browse by section |
| 18 | devanshutak25/3d-resources | 4,800+ 3D, VFX and gamedev tools, assets, tutorials | resource | CC0-1.0 | Searchable site linked from the README |
| 19 | Calinou/awesome-gamedev | Free-software engines, tools and free-culture assets (includes Kenney) | resource | CC-BY-SA-4.0 | Good source of CC0/CC-BY art and audio; credit what needs it |

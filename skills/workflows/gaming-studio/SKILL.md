---
name: gaming-studio
version: 1.0.0
description: >-
  Build games through one studio pipeline: pick the engine and the core loop
  first, then hand engine code, assets, levels, audio, AI generation and editor
  control to the right vendored skill, and verify by playing the build. Use when making, prototyping or polishing any game. Trigger on "make
  me a game", "gaming studio", "game jam", "make it feel juicy".
requires_agent_teams: false
requires_claude_code: false
min_plan: starter
owns:
  directories: []
  patterns: ["docs/game-direction.md"]
  shared_read: ["*"]
allowed-tools: ["Read", "Write", "Edit", "Glob", "Grep", "Bash"]
composes_with:
  [
    "design-studio",
    "nano-banana",
    "site-character-art",
    "playwright",
    "render-sanity",
    "plan-builder",
    "loop-controller",
    "accessibility-audit",
    "performance-agent",
  ]
spawned_by: []
---

# Gaming studio

A game that isn't fun yet is not missing assets. It is missing a loop someone wants to
repeat. Generated game slop looks the same every time: a cube that moves with no
acceleration, no death and no retry, placeholder art with no style, a menu before any
gameplay, and "done" said without anyone pressing a key. This skill gets a playable loop
first and hands each job to the specialist that does it best. Art, polish and tooling come
after the game is fun.

## Finding the studio folder

The vendored skills live in the Skill-Madness checkout at `vendor/gaming-studio/` (call it
`$GSTUDIO`). Find it in this order, because the skill is reached through links from several
agents' folders and a fixed path breaks on other machines and in sandboxes:

1. `$GAMING_STUDIO_HOME`, if set.
2. From this skill's real location, which follows the links:
   `python3 -c "import os,sys;print(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(sys.argv[1]))))),'vendor','gaming-studio'))" <path-to-this-SKILL.md>`
   prints `$GSTUDIO` (this file sits at `<checkout>/skills/workflows/gaming-studio/SKILL.md`).
   Use it if that folder exists; a copied install won't resolve this way.
3. `~/Repos/the-hive-ecosystem/Skill-Madness/vendor/gaming-studio/`.

Skills marked **active** are installed globally and load by name. Skills marked **library**
are not, to keep every agent's skill list short: look up the name in `$GSTUDIO/skills.tsv`,
read the `SKILL.md` at `$GSTUDIO/upstream/<path>` and follow it as if it had loaded. Its
relative links and `scripts/` resolve from that folder. If `$GSTUDIO/upstream` is missing,
run `$GSTUDIO/fetch.sh`; if there is no checkout at all, work from `references/catalog.md`
and say which specialist you could not reach.

Skills marked **template** (Claude-Code-Game-Studios' 78) do not run on their own: they call
that repo's `hooks/`, `.claude/docs/` and `project.yaml`. Read them for method (a GDD, a gate
check, a sprint plan) and do the work directly, or, for a long studio-style project the user
wants run that way, start the project from that repo as a template (catalog row 1).

## Scale to the ask

Match the process to the request; the full pipeline on a small ask wastes the user's time
and buries the game.

- **Quick answer** (engine comparison, "how do I do coyote time?", a tuning value): answer
  in the reply with code if it helps. No files.
- **One piece** (fix the jump, add screen shake, a tilemap, a sound set, one model export):
  go straight to the specialist in the routing table, then play-check that one thing once.
- **A game** ("make me a game", a jam entry, a prototype to test a mechanic): `game-loop`
  leads for a full game, `prototype-fast` for one question, `game-jam` for a deadline. Write
  the five lines below at the top of your notes first.
- **A studio project** (multi-month, GDDs, milestones, a team of agents): write
  `docs/game-direction.md`, then `plan-builder` for the build plan. Offer the
  Claude-Code-Game-Studios template if the user wants its full studio process.

When unsure, take the smaller size and say so; the user can ask for more.

## The pipeline

Run these in order for a game. Each step is one or two lines in your notes, or in
`docs/game-direction.md` for a studio project (if the project already has a GDD or game
brief, that file wins and you only fill gaps).

1. **Fantasy.** One sentence: what the player does and how it should feel ("dodge through a
   collapsing mine and feel lucky to survive").
2. **Core loop.** The 10-second loop (verb, feedback, risk) and the reason to retry. If you
   can't name the retry reason, you don't have a game yet.
3. **Engine.** Keep the project's engine if there is one (`project.godot`, `Assets/` +
   `ProjectSettings/`, `Cargo.toml` with bevy, `phaser` or `three` in `package.json`). For a
   new game pick by delivery, with the reason in one sentence: in-browser 2D, Phaser; in-browser
   3D, three.js; a downloadable or console-bound game, Godot; Rust, Bevy; an existing
   Unity/Unreal/Roblox project, that engine. Check you can build and run it here before
   committing. No engine installed and no browser target is a blocker to report, not a reason
   to switch engines silently.
4. **Playable loop.** Build the smallest version with real input, a fail state and an
   instant retry, using grey boxes. Play it.
5. **Feel.** Read `game-feel`: acceleration, hit-stop, screen shake, squash, sound on every
   action. Tune values in one config file, not scattered literals.
6. **Look and sound.** One art direction (palette, resolution, outline or none) before any
   asset. Then assets, levels and audio through the routing table. For menus, HUD and store
   art that sit outside the game, hand the visual direction to `design-studio`.
7. **Verify** by playing (next section). Fix, replay, then ship (`itch-publish`,
   `steam-publish`, `godot-export`, `unity-build-pipeline`, `unreal-packaging`).

## Verify by playing

Done means someone played it. Check what applies and say which checks you ran.

| Target | Play and check |
| --- | --- |
| Browser game | `web-game-playtest` (or `playwright`): load with no console errors, drive real key or touch input, screenshot start, mid-play, fail and retry; check 1280 and 390 wide if mobile matters; frame time under ~16 ms |
| Godot | `godot --headless` test run (`godot-gdscript-headless-testing`), or godot-mcp `run_project` and read its debug output; an export that launches |
| Unity | unity-mcp: enter play mode, read the console, capture the Game view; a build that launches |
| Bevy, Ebitengine, LÖVE, pygame | `cargo run` / `go run` / `love .` / `python main.py` starts with no errors; a scripted input run or a screenshot from the running window |
| 3D asset from Blender or a generator | Re-import the exported glTF/FBX in the target engine; triangle count and texture size within the budget; scale and up-axis correct |
| Sound effect | Plays in the game at the mixed volume, not only in the generator |

## Routing table

| Job | Go to | Tier |
| --- | --- | --- |
| Make a whole game from an idea, or keep improving one autonomously | `game-loop` | active |
| Test one mechanic fast; jam with a deadline | `prototype-fast`; `game-jam` | active; library |
| Which gamedev skill fits, engine detection | `router` (gamedev-skills) | library |
| Juice: shake, hit-stop, tweens, squash, impact | `game-feel` | active |
| Lighting, materials, particles, "make it look better" | `game-visuals` | active |
| Sprites, pixel art, tilesets, style guides, consistent game art | `create-game-assets`, then `nano-banana` or `site-character-art` for generation | active |
| Playtest a browser game with real input | `web-game-playtest` | active |
| Phaser 4 (and porting from 3) | `phaser4-core`, then its 32 topic skills (`scenes`, `physics-arcade`, `tilemaps`, `tweens`, `particles`, `v3-to-v4-migration`...); `phaser-core`, `phaser-arcade-physics` from gamedev-skills | active, library |
| three.js game end to end: loop, AAA graphics, VFX, UI, debug, QA | `threejs-game-director`, then the `threejs-*` siblings | active, library |
| three.js basics: scene, glTF, materials | `threejs-scene-setup`, `threejs-gltf-loading`, `threejs-materials-lighting` | library |
| PixiJS rendering | `pixijs-rendering` | library |
| Godot 4 (GDScript, C#, scenes, physics, tilemaps, UI, export, multiplayer) | `godot-gdscript` and the other `godot-*` | library |
| Unity 6 (C#, input, physics, navmesh, tilemaps, builds); live editor control | `unity-*`; `unity-mcp-orchestrator` with unity-mcp installed | library |
| Unreal 5 (C++, Blueprints, input, Niagara, packaging) | `unreal-*` | library |
| Bevy, Defold, LÖVE, pygame, Ebitengine, Roblox | `bevy-ecs`, `defold-core`, `love2d-core`, `pygame-core`, `ebitengine-game`, `roblox-*` | library |
| Genre rules: platformer, roguelike, card, puzzle, RPG, FPS, tower defense, survival, VN | `platformer`, `roguelike`, `card-game`, `puzzle`, `rpg`, `fps-shooter`, `tower-defense`, `survival-crafting`, `visual-novel` | library |
| Systems: AI, camera, input, physics tuning, procgen, saves, dialogue, shaders, HUD, level design, audio, performance | `game-ai`, `ai-behavior-trees-utility-ai`, `camera-systems`, `input-systems`, `physics-tuning`, `procedural-gen`, `save-systems`, `dialogue-systems`, `shader-programming`, `game-ui-ux`, `level-design`, `audio-design`, `performance-optimization` | library |
| Blender: run bpy headless or over MCP, then model, UV, PBR, bake, rig, animate, export, optimize | `blender-core`, then the `blender-*` specialist it names (`blender-export-pipelines`, `blender-game-optimization`, `blender-asset-qa`...) | active, library |
| Blender model into Unity | `blender-to-unity` (needs both MCP servers) | library |
| Generated 3D, 2D or audio assets for a three.js game | `threejs-3d-generator` (Tripo), `threejs-image-generator` (Gemini), `threejs-audio-generator` (ElevenLabs) | library |
| GDD, ADRs, sprints, gate checks, playtest reports, launch checklists | Claude-Code-Game-Studios method (`design-system`, `create-architecture`, `sprint-plan`, `gate-check`, `playtest-report`, `launch-checklist`...); `game-docs` for a one-page GDD | template; library |
| Ship to itch.io or Steam | `itch-publish`, `steam-publish` | library |

Engines, editors and generators with no skill (Godot, Bevy, three.js, Tiled, LDtk, jsfxr,
ComfyUI, TRELLIS.2, the godot and blender MCP servers) and the four resource lists are in
`references/catalog.md` with license and install line.

## Tools with no skill

- **Levels.** Tiled (`.tmj`, loads in Phaser with `load.tilemapTiledJSON`, in Godot via an
  importer) for general tile and object maps; LDtk (`.ldtk` JSON with auto-layers and typed
  entities) for 2D platformers and Metroidvanias. Commit the map source, not only the export.
- **Sound effects.** jsfxr: `npm i jsfxr`, or design on sfxr.me and paste the settings into
  code so the sound is reproducible. Good for retro blips; use real recordings for anything
  realistic.
- **Image and 3D generation.** ComfyUI for local image pipelines (sprites, textures, concept
  art) when the user has a GPU; TRELLIS.2 for image-to-3D only with an NVIDIA GPU of 24 GB or
  more. Without one, route to `nano-banana` for images and a paid 3D generator only with
  consent.
- **Editor control over MCP.** godot-mcp (launch the editor, run the project, read debug
  output), unity-mcp (scenes, assets, scripts, play mode), mcp-for-blender (run bpy live, look
  at the viewport). Use them when installed; never install one without asking.

## When a partner skill is missing

| Skill | Do this instead |
| --- | --- |
| `web-game-playtest`, `playwright` | A short Playwright script that opens the game, presses keys with `page.keyboard`, and saves screenshots |
| `nano-banana`, `site-character-art` | Ask before using a paid generator; otherwise draw with shapes and a fixed palette, or use CC0 packs from the catalog (Kenney, listed in rows 17 and 19), and say so |
| `design-studio` | Pick one display font and one palette for menus and HUD and write them into the config |
| `plan-builder` | Write the milestone list in `docs/game-direction.md` yourself |

## Hard rules

- Playable before pretty. No asset generation, menu or settings screen until the core loop
  runs with a fail state and a retry.
- One engine per game, chosen for a stated reason; keep the existing one.
- Every tuning value lives in one config file.
- Original games only: genre and mechanics are fine; a named existing game's characters,
  levels, art, music or look are not, even renamed.
- Licenses: games made with Godot, Phaser, three.js, Bevy, LDtk and jsfxr are free to ship.
  ComfyUI and TRELLIS.2 output follows the license of the model you ran. Tiled's editor is
  GPL but maps you make are yours. mcp-for-blender and ComfyUI are GPL-3.0 tools: use them,
  don't copy their source into a closed game. Check each asset pack's license (CC0; CC-BY
  needs credit) and keep a `CREDITS.md`.
- Paid generators are opt-in and asked for first: `TRIPO_API_KEY`, `GEMINI_API_KEY`,
  `ELEVENLABS_API_KEY` (threejs-game-skills), mcp-for-blender's premium generators,
  `BUTLER_API_KEY` for itch uploads. mcp-for-blender's `execute_blender_code` runs arbitrary
  Python in the user's Blender; save the .blend first. It also has telemetry; tell the user
  where to turn it off (its README, "Telemetry Control").
- Done means played. A game you have not run is not done.

## Output

A quick answer is the reply. One piece is the change plus the play-check you ran. A game is
the runnable build, how to start it, the five pipeline lines, and the screenshots or test
output from play. A studio project adds `docs/game-direction.md` and the plan.

## Triggering test

Must trigger: "make me a little browser game about a frog crossing a highway", "set up a
gaming studio for my Godot project". Must not trigger: "add motion to my landing page"
(`design-studio`), "write a game loop update function in C" (a plain coding question).

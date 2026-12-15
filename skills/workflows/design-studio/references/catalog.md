# Studio catalog: the 40 source repos

Tier: **active** = vendored skill installed globally; **library** = vendored skill, read on
demand from `$STUDIO/skills.tsv`; **resource** = no skill, use the package or files directly.
Licenses were read from each repo on 2026-12-15; re-check before shipping commercial work.

## Components and layouts

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 1 | ui-layouts/uilayouts | Animated layouts, blocks, full components (React, Motion) | resource | MIT | Copy from ui-layouts.com; needs `npm install motion clsx tailwind-merge` |
| 2 | educlopez/smoothui | Animated React + Tailwind v4 + Motion components | active `smoothui` | MIT | `npx shadcn@latest add @smoothui/<name>` |
| 3 | DavidHDev/canvas-ui | Real HTML with WebGL/WebGPU effects over it | resource | MIT + Commons Clause | `npx shadcn@latest add @canvas-ui/<name>`; do not resell as a component product |
| 15 | MengTo/threeui | Live Three.js React components with source | resource | MIT | `npm install @designcodeio/threeui` or `npx @designcodeio/threeui-cli add <name>` |
| 21 | kokonut-labs/kokonutui | 100+ animated components for AI apps | active `kokonutui` | MIT | `npx shadcn@latest add @kokonutui/<name>` |
| 22 | starc007/ui-components (beUI) | Animated components, web and native | active `beui` | MIT (Pro blocks paid) | `npx shadcn@latest add @beui/<name>` |
| 12 | megh-bari/pattern-craft | Background patterns and gradients | resource | MIT | Copy JSX + Tailwind snippets from the site; React only |
| 24 | css-doodle/css-doodle | Generative patterns from CSS in a web component | resource | MIT | `npm install css-doodle` or one script tag; good for textured backgrounds |

## Motion and video

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 4 | iart-ai/motion-skills | Motion graphics and video skills (the repo ships 10) | active: `animation-principles`, `motion-art-direction`, `explainer-video`; library: the rest | MIT | Video skills need Node, ffmpeg and Chromium |
| 5 | nateherkai/scroll-craft | Premium scroll-driven sites, layered heroes | active `scroll-craft` | MIT | Asset generation through kie.ai is opt-in (`KIE_AI_API_KEY`) |
| 6 | cth9191/animate | Procedural canvas animation in set styles, scored, to MP4 | active `animate` | MIT | Three check-ins before it animates |
| 26 | nexu-io/motion-anything | Motion router, MOTION-SPEC, ~400 recipes, GSAP skills | active `motion-anything`; library `gsap-*`, `web-to-design-md`, `web-shader-extractor` | Apache-2.0 | Router reads `MOTION-SPEC.md` from the vendored checkout |
| 27 | gkurt/tegaki | Handwriting animation for any font | resource | MIT | `npx tegaki "Text" --font <name> -o out.svg` or `npm install tegaki` |
| 14 | guillermolg00/morphicons | Morph any SVG icon into another with springs | resource | MIT | `npm install morphicons` |

## Type

| # | Repo | Character | License | Use |
|---|---|---|---|---|
| 7 | subframe7536/maple-font | Rounded mono with ligatures, Nerd Font builds | OFL-1.1 | `brew install --cask font-maple-mono-nf` locally; self-host woff2 from releases on the web |
| 8 | github/mona-sans | GitHub's variable sans (width and weight axes) | OFL-1.1 | woff2 in the repo's `fonts/` folder |
| 9 | rektdeckard/departure-mono | Pixel mono, lo-fi technical | MIT | `brew install font-departure-mono`; labels and accents only |
| 28 | arrowtype/recursive | One variable font from sans to mono, with a Casual axis | OFL-1.1 | Google Fonts or the repo's release files |
| 29 | 0xType/0xProto | Programming font tuned for legibility | OFL-1.1 | Files in the repo's `fonts/` folder |

## Color

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 10 | rvanwijnen/spectral.js | Pigment-style color mixing (no grey midpoints) | resource | MIT | `npm install spectral.js`; use for gradients and tints that stay saturated |
| 11 | kepano/flexoki | Inky palette for prose and code, light and dark | resource | MIT | Copy the CSS variables from `css/`; themes for many editors and terminals |
| 30 | sharkdp/pastel | Generate, mix, convert and check colors in the terminal | resource | MIT/Apache-2.0 | `brew install pastel`; `pastel gradient`, `pastel distinct`, `pastel format hex` |
| 31 | nevertoday/world-traditional-colors | Traditional named colors and 10 palette skills | library `xxd-*` | GPL-3.0 | Start with `xxd-palette-builder`; `xxd-accessible-color` repairs contrast |

## Icons, emoji, logos

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 13 | microsoft/fluentui-emoji | Friendly 3D, flat and high-contrast emoji | resource | MIT | PNG/SVG in `assets/`; content and illustration, not UI controls |
| 32 | pqoqubbw/icons | Animated Lucide-style icons | resource | MIT | Copy from lucide-animated.com; needs `motion` |
| 33 | itshover/itshover | Icons that animate on hover | resource | Apache-2.0 | `npx shadcn@latest add https://itshover.com/r/<icon>.json` |
| 34 | basmilius/meteocons | Animated weather icons, SVG and Lottie | resource | MIT | `npm install @meteocons/svg` or `@meteocons/lottie` |
| 35 | lobehub/lobe-icons | Every AI model and provider logo as components | active `lobe-icons` | MIT | `npm i @lobehub/icons`; static SVG/PNG on unpkg |
| 36 | pheralb/svgl | Clean SVG brand logos | resource | MIT | Browse svgl.app; check each brand's guidelines |

## 3D, maps, posters

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 16 | HaD0Yun/CozyClay | Block scenes, pose characters, plan cameras in the browser | active `cozyclay-previs`, library `cozyclay-mcp` | AGPL-3.0 | `npx -y cozyclay`; sends anonymous usage counts unless `cclay telemetry off` |
| 17 | viettranx/3dviz-pro-max | Idea to Three.js or Blender scene, with grounded subject data | active `3dviz-pro-max` | MIT | Python scripts in the skill; Blender optional |
| 23 | nidorx/matcaps | Hundreds of matcap textures | resource | none stated in repo | PNGs by size folder; check source before commercial use |
| 25 | cartesiancs/map3d | 3D city maps from OpenStreetMap, export GLB | resource | MIT | Run the app; OSM heights can be wrong, credit OpenStreetMap |
| 37 | originalankur/maptoposter | Minimal map posters of any city | resource | MIT | `python create_map_poster.py -c <city> -C <country> -t <theme>`; credit OpenStreetMap |

## Capture, export, ship

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 38 | zumerlab/snapdom | DOM node to PNG, SVG, canvas or PDF | active `snapdom` | MIT | `npm i @zumer/snapdom` |
| 39 | kane50613/takumi | JSX to OG images and PDFs, fast | active `takumi-og-image`, library `takumi-*` | Apache-2.0/MIT | See the skill for runtime setup |
| 19 | ParthJadhav/app-store-screenshots | App Store and Play screenshots end to end | active `app-store-screenshots` | MIT | Next.js template inside the skill |
| 20 | bernaferrari/FigmaToCode | Figma to HTML, Tailwind, Flutter, SwiftUI | resource | GPL-3.0 | Figma community plugin; output is a starting point, re-token it |

## Design agents and method

| # | Repo | What it gives you | Tier | License | Use |
|---|---|---|---|---|---|
| 18 | superdesigndev/superdesign | Open-source design agent inside the IDE | resource | AGPL-3.0 (mostly) | IDE extension; adds its own agent rules on init, review them |
| 40 | bitjaru/styleseed | Design-method engine: tokens, layout, review, render checks | active `styleseed`, library `ss-learn` | MIT | One entry skill with 22 workflows inside |

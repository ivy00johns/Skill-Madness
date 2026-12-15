---
name: design-studio
version: 1.0.0
description: >-
  Route visual design work through one studio pipeline: commit a direction,
  then hand type, color, motion, 3D, video, OG images and store screenshots to
  the right vendored skill, and verify on a render. Use when building or
  restyling any UI, page, animation or graphic. Trigger on "design studio",
  "make it look professional", "this looks like AI slop", "add motion".
requires_agent_teams: false
requires_claude_code: false
min_plan: starter
owns:
  directories: []
  patterns: ["docs/design-direction.md"]
  shared_read: ["*"]
allowed-tools: ["Read", "Write", "Edit", "Glob", "Grep", "Bash"]
composes_with:
  [
    "ui-brief",
    "lantern-design-profile",
    "frontend-agent",
    "design-token-guard",
    "marketing-site-build",
    "site-character-art",
    "nano-banana",
    "playwright",
    "accessibility-audit",
    "claude-design-brief",
  ]
spawned_by: []
---

# Design studio

AI slop is not a lack of components. It is the absence of decisions: Inter on white, a
purple-to-blue gradient, three equal cards, a fade-up on every block, emoji as icons. This
skill makes the decisions first, then hands each job to the specialist that does it best.
Libraries come last.

## Finding the studio folder

The vendored skills live in the Skill-Madness checkout at `vendor/design-studio/` (call it
`$STUDIO`). Find it in this order, because the skill is reached through links from several
agents' folders and a fixed path breaks on other machines and in sandboxes:

1. `$DESIGN_STUDIO_HOME`, if set.
2. From this skill's real location, which follows the links:
   `python3 -c "import os,sys;print(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(sys.argv[1]))))),'vendor','design-studio'))" <path-to-this-SKILL.md>`
   prints `$STUDIO` (this file sits at `<checkout>/skills/workflows/design-studio/SKILL.md`).
   Use it if that folder exists; a copied install won't resolve this way.
3. `~/Repos/the-hive-ecosystem/Skill-Madness/vendor/design-studio/`.

Skills marked **active** are installed globally and load by name. Skills marked **library**
are not, to keep every agent's skill list short: look up the name in `$STUDIO/skills.tsv`,
read the `SKILL.md` at `$STUDIO/upstream/<path>` and follow it as if it had loaded. If
`$STUDIO/upstream` is missing, run `$STUDIO/fetch.sh`; if there is no checkout at all, work
from `references/catalog.md` and say which specialist you could not reach.

## Scale to the ask

Match the process to the request; the full pipeline on a small ask wastes the user's time
and buries the answer.

- **Quick pick** (a palette, a font pairing, one component's styling, "does this look
  okay?"): answer in the reply. Use the type table, the color guidance and the hard rules;
  no direction document, no render loop unless something was built.
- **One piece** (restyle a screen, one OG image, one animation, a set of store screenshots):
  write the brief and direction as five or six lines at the top of your work (reply, notes
  or PR description), route to the specialist, and run the verification for that output
  type once, with one fix pass. If the piece moves, read `animation-principles` too; it is
  short and is where most motion slop gets caught.
- **Full build** (a site, an app's UI, a brand, a launch package, or anything the user calls
  a redesign): run the whole pipeline below and keep `docs/design-direction.md`.

When unsure, take the smaller size and say so; the user can ask for the full treatment.

## The pipeline

Run these in order for a full build. Each step writes its decision into
`docs/design-direction.md` (create it if the project has no design profile; if it has one,
such as a `lantern-design-profile` output or a StyleSeed registry, that file wins and you
only fill gaps).

1. **Brief.** One sentence each: who it is for, the one thing it must make them feel or do,
   and the single moment worth remembering. Non-trivial UI: run `ui-brief` first.
2. **Direction.** Commit to one named aesthetic with a reference (a real product, a print
   tradition, a film). Write three words it is and three it is not. Existing product: run
   `styleseed` to resolve and preserve its system instead of inventing a new one.
3. **Layout.** Choose the grid, the density and where the eye lands first. Break symmetry on
   purpose at least once. Landing pages with a scroll story: `scroll-craft`.
4. **Type.** Pick at most two families with a reason (see the type table below). Set a scale
   (ratio, not ad-hoc sizes), tracking for display sizes, and line length 60–75ch for prose.
5. **Color.** Build the palette as tokens before any component. Start from a named system
   (Flexoki, world traditional colors) or derive one with pastel/Spectral.js; one accent,
   neutrals with a temperature, contrast checked to AA. Hand the tokens to
   `design-token-guard`.
6. **Components.** Only now reach for a registry (table below). Restyle what you install to
   the tokens; an unthemed shadcn block is slop.
7. **Motion.** Read `animation-principles` and spend a motion budget: one signature move,
   functional feedback, nothing else. `prefers-reduced-motion` always has a real fallback.
8. **Assets.** Icons from one family only. Logos from SVGL or Lobe Icons, never redrawn.
   Generated imagery through `nano-banana` or `site-character-art` with a style reference.
9. **Verify** by output type (next section), walking `references/slop-checklist.md`
   against what you rendered, not the code. Run `accessibility-audit` for anything public.
   Fix, re-render, then ship.

## Verify by output type

The point is to look at what the user will see. Check only what applies to the thing you
made, and say in your notes which checks you ran.

| Output | Render and check |
| --- | --- |
| Web page or app screen | Screenshots at 1440, 1024 and 390 wide; dark mode if the design has one; reduced motion on; no sideways scroll; fonts actually loaded |
| Fixed-size image (OG card, store screenshot, poster) | Exact pixel size; no transparency where the platform rejects it; legible at the size people first see it (App Store search ~220px wide, social feed ~500px); one shared palette and type across a set |
| Video or animation file | Duration and frame rate with `ffprobe`; stills at start, middle and end; numbers on screen match the data; state which reading of the data you chose (per period or running total) |
| Component | Rest, hover, focus, active, disabled, loading and error states in one screenshot sheet |

## When a partner skill is missing

Codex, Hermes and other hosts may not have every Skill-Madness skill. Do the job directly
instead of skipping it:

| Skill | Do this instead |
| --- | --- |
| `ui-brief` | Write the brief as the five or six lines from "Scale to the ask" |
| `playwright` | A short Python or Node Playwright script that sets the viewport and saves screenshots |
| `design-token-guard` | Search the stylesheets for raw hex/rgb values outside the token block and move them into tokens |
| `accessibility-audit` | Compute text contrast for every color pair, tab through the page once, and run `@axe-core/playwright` if npm is reachable |
| `nano-banana`, `site-character-art` | Ask before using a paid image generator; otherwise design without photos and say so |
| `prose-slop-guard` | Reread every headline and button against the copy section of the slop checklist |

## Routing table

| Job | Go to | Tier |
| --- | --- | --- |
| Preserve or set up a project design system, tokens, review | `styleseed` | active |
| Premium scroll-driven landing page, layered hero | `scroll-craft` | active |
| Motion language, pacing, what not to animate | `motion-art-direction` | active |
| Make motion feel natural (easing, timing, follow-through) | `animation-principles` | active |
| "Add motion" to a page from one sentence; 400 recipes | `motion-anything` | active |
| GSAP timelines, ScrollTrigger, React, performance | `gsap-core` then `gsap-scrolltrigger`, `gsap-timeline`, `gsap-react`, `gsap-performance`, `gsap-plugins`, `gsap-utils`, `gsap-frameworks` | library |
| Short explainer, story or history animation with score | `animate` (styled, check-ins) or `explainer-video` | active |
| Remotion video, bar-chart race, animated infographic | `remotion-video`, `chart-animation`, `animated-infographic` | library |
| Canvas-drawn film, lower thirds, repo launch video, b-roll over talking head | `javascript-animation`, `lower-thirds`, `repo-launch-video`, `talking-head-b-roll` | library |
| 3D scene, explainer or interactive model (Three.js or Blender) | `3dviz-pro-max` | active |
| Pose characters and plan camera moves for AI video | `cozyclay-previs`, `cozyclay-mcp` | active, library |
| App Store / Play Store screenshots | `app-store-screenshots` | active |
| OG image, social card, PDF from JSX | `takumi-og-image`, then `takumi-fonts`, `takumi-debug`, `takumi-performance`, `takumi-deploy`, `takumi-migrate` | active, library |
| Capture a DOM node as PNG/SVG/PDF | `snapdom` | active |
| Animated React components (AI chat, cards, text effects) | `kokonutui`, `smoothui`, `beui` | active |
| AI model and provider logos as components | `lobe-icons` | active |
| Palette from traditional named colors, brand system, data-viz palette, contrast repair | `xxd-palette-builder`, `xxd-brand-system`, `xxd-data-viz`, `xxd-accessible-color`, `xxd-ui-token` and the other `xxd-*` | library |
| Turn a live site's look into a DESIGN.md, or lift a shader you are licensed to reuse | `web-to-design-md`, `web-shader-extractor` | library |

Everything else from the 40 source repos (fonts, color tools, icon sets, pattern and 3D
libraries, Figma export, poster generator) has no skill: `references/catalog.md` says what each
is, its license, and the exact install line.

## Type table

| Feel | Display / UI | Mono | Note |
| --- | --- | --- | --- |
| Product, confident | Mona Sans (variable width and weight) | 0xProto | Use width axis for headlines instead of a second family |
| Warm, playful tool | Recursive (Casual axis up) | Recursive Mono, same file | One variable font covers sans and mono |
| Developer, crafted | Mona Sans or system UI | Maple Mono (ligatures, rounded) | Good for docs, terminals, code blocks |
| Lo-fi, technical, retro | Departure Mono for labels and accents only | Departure Mono | Pixel font: use at multiples of its native size, never for body |
| Editorial prose | Newsreader or Literata (OFL, Google Fonts), or another serif chosen on purpose | 0xProto | Pair with Flexoki for an ink-on-paper page |

All five are OFL or MIT: self-host the woff2 files, subset them, and `font-display: swap`.

## Hard rules

- Decide before you install. No component library is imported until steps 1–5 are written.
- One accent color, one icon family, at most two type families, one signature motion.
- Never ship default Tailwind/shadcn colors, `Inter` without a reason, centered-everything
  heroes, gradient text as decoration, glassmorphism without a light source, or emoji as UI
  icons (Fluent Emoji is for content and illustration, not controls).
- Every animation respects `prefers-reduced-motion` and never blocks reading or input.
- Brand logos come from SVGL or Lobe Icons; check each brand's usage guidelines before use.
- Licenses: Canvas UI is MIT plus Commons Clause (do not sell it as part of a component
  product); Superdesign and CozyClay are AGPL-3.0 and FigmaToCode is GPL-3.0 (use as tools,
  do not copy their source into closed client code); world traditional colors skills are
  GPL-3.0 (fine to use, do not relicense the dataset); beUI Pro needs a paid license.
- Paid generators are opt-in: scroll-craft's kie.ai assets need `KIE_AI_API_KEY`,
  talking-head-b-roll's best transcription needs `ELEVENLABS_API_KEY`. Ask before spending.
  The CozyClay npm CLI sends anonymous usage counts; offer `cclay telemetry off`.
- Done means verified on a render. A design you have not looked at is not done.

## When this is Andon

For Andon's own board UI, run this pipeline inside `andon-dev`'s invariants: read the existing
tokens first, keep the board's information density, and treat motion as status feedback
(card moves, gate results) rather than decoration.

## Output

What the user sees depends on the size of the ask: a quick pick is the answer in the reply; one
piece is the artifact plus the short direction and the checks you ran; a full build adds
`docs/design-direction.md` (or the project's existing profile, updated) and the verification
renders with the slop checklist marked pass or fixed.

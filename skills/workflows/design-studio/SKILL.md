---
name: design-studio
version: 1.3.0
description: "Design or redesign a UI for mobile screens, dashboards or a search flow while preserving visual direction."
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

Render realistic content at the narrowest supported width and a wider size before and after the change. Compare total height, the primary action’s position, wrapping and repeated text. Give the decision visual priority, distinguish repeated items and state shared detail once. Keep essential evidence visible. Explain meaningful height increases and check keyboard focus and activation through pending, failure and success states.

The design owner turns a user task and project evidence into a direction the builder can verify.
Reuse the existing brief, profile and tokens. Follow the user's requested changes and preserve
the rest. A functional patch that keeps the current design needs no new direction.

## Resolve only the specialist you need

Check the host's available skills first. The routing table describes installation tiers.
Even an **active** entry can be absent. When direct invocation is unavailable, read the
selected skill's instructions through the host's permitted file tools. For **library** or
missing entries, look for `skills.tsv` under `$DESIGN_STUDIO_HOME` or the checkout's
`vendor/design-studio/` relative to this skill's real location. Match the exact name and
read `upstream/<path>/SKILL.md` there if present.

If unavailable, use the local fallback below or the relevant guidance in
`references/catalog.md`. Continue with the tools available, name any missing capability
that affected the result, and distinguish manual work from specialist execution.
Do not fetch the vendor collection, install global links or change host settings as a
side effect of designing. A request for setup is separate.

## Scale to the ask

Match the process to the request; the full pipeline on a small ask wastes the user's time
and buries the answer.

- **Quick pick** (a palette, a font pairing, one component's styling, "does this look
  okay?"): answer in the reply. Use the type table, the color guidance and the quality checks;
  no direction document, no render loop unless something was built.
- **One piece** (restyle a screen, one OG image, one animation, a set of store screenshots):
  write the brief and direction as five or six lines at the top of your work (reply, notes
  or PR description), route to the specialist, and run the verification for that output
  type. Recheck any fixes. For motion, consult `animation-principles` if available.
- **Full build** (a site, an app's UI, a brand, a launch package, or anything the user calls
  a redesign): run the pipeline below and keep one project direction.

When unsure, take the smaller size and say so; the user can ask for the full treatment.

## The pipeline

Keep a single direction in the existing project profile, or `docs/design-direction.md` for a
new full build. With read-only access or a narrower file assignment, return decisions inline
to the owner. Hand off the direction once. When called by a builder, return to that builder
without dispatching another build.

1. **Brief.** Use an existing brief or apply `ui-brief` once for non-trivial UI. Identify the
   intended user, a real task, and the content or interaction that proves the product's value.
2. **Direction.** Ground a concrete choice in a project artifact, user reference or domain
   convention. For a new design with multiple plausible layouts, compare two ways of organizing
   the actual content and pick the one that best supports the task. Preserve established systems
   with `styleseed` or by reading the project's tokens and representative screens.
3. **Layout.** Decide what must be seen together, what comes first on small screens and what
   can recede. A dispatcher needs simultaneous exceptions and routes. A buyer may need to
   inspect one product at a time. Use a scroll story only when sequence matters.
4. **Type and color.** Start from existing tokens. For a blank slate, try one accent and one
   or two type families. Adjust for brand, script coverage, legibility and data semantics.
   Preserve distinct status cues beyond color. Validate contrast and token usage.
5. **Components and assets.** Reuse project primitives and real content first. Adapt any new
   components to the chosen system. Use approved assets. Route to `marketing-site-build`
   only for a Lantern family site. For other sites use the project's frontend workflow.
6. **Motion.** A static design is valid. Add movement when it conveys state, guides attention
   or serves an explicit creative goal. Provide a reduced-motion experience.
7. **Verify.** Inspect a representative render before repeating its layout. Use the checks
   below and `references/slop-checklist.md`. Run an accessibility review for public UI.
   Correct problems, then inspect the revised output.

## Prove the primary action

For interactive work, trace one real record from the initial screen through a decision to
the visible outcome. Keep the identifying detail, reason to act and next control together.
Use the longest credible value and two similar records. At narrow widths preserve the
distinguishing text and reachable controls. Wrap long identifiers or provide their full
value on demand. Check clipped children even if the page itself has no horizontal scroll.

Exercise only states the product can reach. For example, in a booking flow:

1. Filter to no matches. Give a way back that restores results and keyboard focus.
2. Choose a slot and submit twice in quick succession. Show pending feedback immediately,
   prevent duplicate writes and keep the selected slot visible.
3. Simulate a failed save. Announce the error, retain valid input and make retry reachable
   by keyboard. After recovery, confirm exactly one booking and a meaningful focus target.
4. If selection can change while pending, deliver the older response last. It must never
   replace the current detail or apply an action to the wrong record.

Give each state one clear next action. Replace a failed submit with retry, avoid duplicate
announcements and distinguish confirmed causes from unknown failures. Do not invent
operational facts to make a sparse record feel richer. Remove repeated labels and panels
that add no decision. Let content density and reading order determine grouping.

Use fixtures or a test boundary for writes. Repeat the critical path with keyboard only
and at the smallest supported viewport. Record the action, expected change and observed
result. For static mockups, annotate relevant transitions and leave behavior unverified.

## Verify by output type

Compare the render with the brief. Name the visible detail that supports the main task and
exercise it when interactive. If swapping the title and logo would fit an unrelated product,
revisit the content and hierarchy before polishing. Record the relevant screen, frame or state,
the observed result and any unresolved defect. Without render access, mark visual review
**unverified**. Without the required input data, request it before claiming a factual result.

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
| `playwright` | Use the available browser or local Playwright to exercise the task and inspect screenshots. Respect any stricter project gate |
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

## Quality checks

- Choose components after the brief and direction. Use the type table as examples.
- Keep controls recognizable and preserve existing brand and accessibility constraints.
  Justify prominent decoration by its contribution to the brief.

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

Honor the requested format first. For a raw file response, return only the file contents
without fences, process notes or trailing commentary. Never claim an unperformed check.

What the user sees depends on the size of the ask: a quick pick is the answer in the reply; one
piece is the artifact plus the short direction and the checks you ran; a full build adds
`docs/design-direction.md` (or the project's existing profile, updated) and the verification
renders with the checklist results, including failed or unverified items.

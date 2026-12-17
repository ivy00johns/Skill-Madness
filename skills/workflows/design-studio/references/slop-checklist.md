# Slop checklist

Walk this against what you rendered (see "Verify by output type" in SKILL.md); skip sections that do not apply to the output.
Mark each relevant check pass, fixed and rechecked, failed or unverified. Link evidence for the primary task.

## Direction

- [ ] A visible choice follows from the brief or existing product.
- [ ] A stranger could tell this product from its nearest competitor with the logo covered.
- [ ] The intended audience can see what to do first. The main interaction produces the expected result.

## Layout

- [ ] The layout reflects how people compare, read or act on this content.
- [ ] Clear first, second and third read at a glance (squint test).
- [ ] Spacing comes from a scale; no one-off margins. Alignment edges are shared.
- [ ] The 390px layout was composed, not just stacked.

## Type

- [ ] Each type family serves a purpose. No accidental Inter / system fallback.
- [ ] Type hierarchy remains legible with real content, long labels and zoom.
- [ ] Prose lines are 60–75 characters. No widows in headlines.
- [ ] Numbers in tables use tabular figures.

## Color

- [ ] Palette is tokens; no raw hex in components (`design-token-guard` passes).
- [ ] Accent and status colors have clear roles. Meaning survives without color.
- [ ] No default purple-blue gradient, no gradient text as decoration.
- [ ] Text and UI meet WCAG AA in both themes.

## Components

- [ ] Every installed registry component is restyled to the tokens (radius, shadow, color, type).
- [ ] Shadows and blur have one consistent light direction.
- [ ] Empty, loading and error states exist and look designed.

## Motion

- [ ] Motion serves an explicit purpose. Static output is valid.
- [ ] No fade-up on every section. Nothing animates that the user did not cause or need.
- [ ] Easing is chosen (not linear, not one default everywhere).
- [ ] `prefers-reduced-motion` gives a complete, readable page.

## Assets

- [ ] One icon family, one stroke weight. No emoji as controls.
- [ ] Logos are official SVGs, not redrawn; brand guidelines respected.
- [ ] Generated images share one style reference and lighting; no warped text or hands.
- [ ] Images are sized, compressed (webp/avif) and have alt text.

## Copy

- [ ] No "Unlock the power of", "Seamless", "Elevate", "Revolutionize", or rocket emoji.
  Run `prose-slop-guard` if it is installed.
- [ ] Headlines say something specific and checkable about this product.

## Ship

- [ ] Verify keyboard access, contrast and any serious automated findings.
- [ ] Record which renders were inspected and what remains unresolved.

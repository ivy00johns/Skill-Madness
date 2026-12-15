# Slop checklist

Walk this against what you rendered (see "Verify by output type" in SKILL.md); skip sections that do not apply to the output.
Every line is pass or fixed. "Fine in the code" does not count.

## Direction
- [ ] You can name the aesthetic and its reference in one line, and the page looks like it.
- [ ] A stranger could tell this product from its nearest competitor with the logo covered.
- [ ] There is one memorable moment, and only one.

## Layout
- [ ] Not a centered hero over three equal cards over a centered CTA.
- [ ] Clear first, second and third read at a glance (squint test).
- [ ] Spacing comes from a scale; no one-off margins. Alignment edges are shared.
- [ ] The 390px layout was composed, not just stacked.

## Type
- [ ] At most two families, each with a stated reason. No accidental Inter / system fallback.
- [ ] Sizes follow a ratio; display text has tightened tracking; body is 16px or larger.
- [ ] Prose lines are 60–75 characters. No widows in headlines.
- [ ] Numbers in tables use tabular figures.

## Color
- [ ] Palette is tokens; no raw hex in components (`design-token-guard` passes).
- [ ] One accent. Neutrals have a temperature (not pure #000 / #fff greys) unless that is the point.
- [ ] No default purple-blue gradient, no gradient text as decoration.
- [ ] Text and UI meet WCAG AA in both themes.

## Components
- [ ] Every installed registry component is restyled to the tokens (radius, shadow, color, type).
- [ ] Shadows and blur have one consistent light direction.
- [ ] Empty, loading and error states exist and look designed.

## Motion
- [ ] One signature move; everything else is feedback under ~250ms.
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
- [ ] Lighthouse/axe has no serious issues; fonts are subset and self-hosted.
- [ ] Screenshots are saved next to the direction doc as the record of what was approved.

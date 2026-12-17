# UI brief template

Use the product's vocabulary. Remove guidance and inapplicable sections before handing off.

## Purpose and scope

Who uses this screen, what do they need to accomplish, and how will they know it worked?
List in-scope routes and boundaries. If the work is intentionally UI-only with a pending
integration, mark **SHELL** at the beginning and name that integration.

## Evidence and direction

Identify the relevant current screen, user instruction, domain constraint or supplied
reference. For a rebuild, describe the observed failure and what must be preserved.
State the most important design choice and why it improves the task. Name one plausible
alternative that would make the task harder and explain the tradeoff.

## Screen behavior

For each main route, specify the first thing visible, the action, the resulting state and
how users recover if it fails. Include representative content and meaningful edge cases.
Explain what stays together on mobile and what changes at wider sizes.

## Implementation notes

Name existing components, tokens, assets and data contracts worth reusing. Describe any
new primitives that need to be shared. Include motion only where it helps and provide
a reduced-motion alternative. Respect repository conventions for responsive layouts,
source guards and file ownership. Identify the next owner and any material unknowns.

## Definition of done

- [ ] Exercise the main task in a real browser with zero console errors. State the exact
  result to observe. When value depends on live data, verify an authorized real path
  end to end. A fixture alone cannot certify that integration.
- [ ] Compare rendered screenshots with the baseline or written target. Include project
  breakpoints or default to 375 × 667 and 1440 × 900. Test long content, overflow,
  focus visibility and usability at narrow widths.
- [ ] Check keyboard navigation, labels, contrast and applicable accessibility requirements
  (default WCAG 2.2 AA). Resolve Blocker and Serious findings. Include automated checks
  when available and identify remaining manual checks.
- [ ] Run applicable project tests and required source guards. Name evidence for each
  outcome and label any unperformed check unverified.

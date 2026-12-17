---
name: ui-brief
version: 1.3.1
description: "Write a UI brief for an app or redesign before visual design and implementation."
requires_agent_teams: false
requires_claude_code: false
min_plan: starter
owns:
  directories: []
  patterns: []
  shared_read: ["*"]
allowed-tools: ["Read", "Write", "Edit", "Glob", "Grep", "Bash"]
composes_with: ["ui-ux-pro-max", "frontend-design:frontend-design", "superpowers:brainstorming", "ux-review", "frontend-agent", "orchestrator", "playwright", "accessibility-audit"]
spawned_by: []
---

# UI Brief

Write a brief that another person or model can implement and verify. A request for a brief
ends with the spec. For an implementation request, return the brief to the active builder.
For mockups explicitly requested on the Claude Design canvas, use `claude-design-brief`
if available.

## Discover the task

Read the current request and available project instructions, design profile, tokens, routes,
components, dependencies and relevant decisions. Reuse the parts that still apply. Prefer
the user's current direction over older examples. Distinguish observed behavior from assumptions.

- **Greenfield.** Identify a user, the decision or action they came for and representative
  content. Use the user's vision or examples when available. An existing reference app is optional.
- **Rebuild.** Inspect the current screen or screenshot when possible. Describe a specific
  obstacle, its consequence and what already works. If visual inspection is unavailable,
  label any proposed diagnosis provisional and specify what to inspect during implementation.

If the primary task remains ambiguous and the answer would change the design, ask one focused
question. Resolve smaller details from the project and record consequential assumptions.

## Make a concrete choice

Describe what a successful user can see or do that distinguishes this product. Show how
one layout decision helps them. For example, when dispatchers compare delayed trips, keep
scheduled and actual departure beside each other even on a phone. A full-width summary
above every trip would push those comparisons off screen.

Use supplied references for specific properties such as density or reading order. Explain
which parts to keep, what to avoid and why. Derive a direction from content and domain
constraints when there are no references. Preserve the current design language unless
the request calls for changing it. Specify fonts, motion and colors only where useful.

## Write and hand off

Use `references/brief-template.md` as a checklist. Keep only the sections that affect
implementation or verification. Give the most detail to the primary task. Explain why
each non-obvious constraint matters and separate firm requirements from suggestions.

- **Standalone spec.** Use the requested destination or `UI-CHALLENGE.md` at the project
  root. Preserve earlier versions unless asked to edit them. If files cannot be written,
  deliver paste-ready Markdown in the reply.
- **Inside a build.** Supply the brief inline to the current design owner or builder.
  Reuse the active plan or direction document. Avoid duplicate files or recursive calls.
  Name only relevant available skills. Describe how to do the work directly when a partner
  is unavailable.

## Check before returning

- [ ] Can a builder identify the primary task, actual routes or intended screens, project
  constraints and an observable improvement?
- [ ] Does the brief say how the task works at narrow and wide sizes, including failure
  and recovery where relevant?
- [ ] Does the definition of done require a browser run with zero console errors, comparison
  against the previous screen, supplied target or written acceptance criteria, and an
  accessibility check?
- [ ] If value depends on a service, does the brief require one authorized real end-to-end
  result? If the backend is deliberately excluded, label the spec **SHELL** at the top and
  identify the unverified integration.

Summarize the design decision and where the brief lives. A brief specifies future tests.
Only report results for checks actually run.

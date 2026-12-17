---
name: diagnose-loop
version: 1.4.0
description: "Debug failures when verification rejects valid evidence, accepts incomplete results or fails intermittently."
requires_agent_teams: false
requires_claude_code: false
min_plan: starter
owns:
  directories: []
  patterns: []
  shared_read: []
allowed-tools: ["Read", "Write", "Edit", "Bash", "Grep", "Glob"]
composes_with: ["playwright", "qe-agent", "architecture-rescue"]
spawned_by: []
---

# Diagnose Loop

For an obvious local defect, use the smallest check that exposes it. For incorrect decisions or intermittent failures, build a fast reproducer.

1. Trace each decisive field from the code that writes it to the consumer. Check when it is set, cleared or overwritten, including cancellation and partial writes. Cite the producer. If unavailable, ask for the missing source or record the uncertainty. Never guess a status from a label.
2. Replay a known-good real fixture through the public entry point. Change one fact to reproduce the failure. Test missing and contradictory evidence, including stale successful data after an unsuccessful transition. A fix that rejects every input fails the control.
3. Run the project compiler and a focused integration check with the patch in its real module. Verify the consumer receives the intended result. Record commands and results. If tools or fixtures are missing, mark the affected check unverified.

If these checks settle the issue, stop. Otherwise expand the loop below around the first unexplained result.

## Evidence checks

For a claimed repair, derive the required assertions from the original evidence. Check each original name is an own key with a literal passing value in the new evidence. Checking only the surviving values lets a removed assertion masquerade as a fix. Respect the contract for additional checks.

Prove the guard works. Start from an accepted real pair, remove one previously failing assertion while leaving other passes intact and require rejection. Repeat for an original passing assertion. Exercise the public consumer too. Keep these tests in the project when authorized.

When reconciling several records, check whether local choices can strand a valid match. Compare small overlapping cases against an independent exhaustive oracle, including ties and input permutations. Check scale separately.

## Phase 1 — Build a feedback loop (THE SKILL)

**Spend disproportionate effort here. Be aggressive. Be creative. Refuse to give up.**

Every later phase mechanically consumes Phase 1's output. A fast deterministic loop turns hypothesizing into a binary search; a slow or noisy loop turns it into guessing. Building the loop is the work — the rest is bookkeeping.

A good loop has three properties: it runs in seconds, it returns a binary pass/fail signal, and it fails for the same reason every time. Optimize for those before doing anything else.

### Ten ranked ways to construct a loop

In order of cost — pick the cheapest one that actually reproduces the bug.

1. **Existing failing test** — cheapest possible signal; the harness already exists.
2. **New failing test that captures the bug** — write the assertion, watch it fail, then start.
3. **`curl` / HTTP request that reproduces** — for API and webhook bugs; capture as a shell script so it replays in one line.
4. **CLI command + `diff` against known-good output** — golden-file testing for any tool that emits text.
5. **Visible browser script** (Playwright, non-headless) for UI bugs — compose with the `playwright` skill. Never diagnose UI behavior from a headless run or from reading the component source: rendering and interaction bugs only show up in a real browser. Run Playwright with `headless: false` and keep the visible window part of the loop.
6. **Trace/log replay** — when the bug only happens in production, dump the request and replay it locally.
7. **Throwaway harness script** in the repo's language — a 20-line file that imports the buggy module and exercises it directly.
8. **Property-based / fuzz test** — when the bug is data-dependent and you don't yet know which input triggers it.
9. **`git bisect`** — when the bug is recent and a known-good commit exists; the loop *is* the bisect script.
10. **Differential testing** against a reference implementation — for parser, compiler, or protocol bugs where "correct" is defined elsewhere.

**Last resort:** Human-in-the-loop bash harness — the user runs a step, the agent reads stdout. See `scripts/hitl-loop.template.sh`. Use this only when none of the above are reachable (e.g., bug needs physical hardware, a paid third-party service, or a manual UI step). Concrete snippets for all ten methods live in `references/feedback-loop-recipes.md`.

## Iterate on the loop itself

Make the loop faster, sharper, and more deterministic *before* using it to investigate. A 30-second loop that fires automatically beats a 5-second loop you have to remember to run. Sharpen by narrowing the test surface, stripping irrelevant setup, and removing log noise that hides the signal.

## Non-deterministic bugs

If the bug reproduces less than half the time, you don't have a loop yet — you have a coin flip. Raise the reproduction rate from ~1% to ~50% before doing anything else. Methods:

- Tighten the loop (smaller test surface, fewer dependencies)
- Run it in parallel (`for i in {1..20}; do ...; done &`) to surface races
- Deliberately stress the system: throttled CPU, slow network, constrained memory, deliberate clock skew

## Phase 2 — Reproduce

Run the loop and confirm it shows *the user's* failure, not a nearby one. Read the failing assertion or output character-by-character against the reported symptom. Two bugs that look alike are still two bugs.

## Phase 3 — Hypothesize

Generate three to five ranked falsifiable hypotheses. Each one uses the format in `references/hypothesis-format.md`: "If `<X>` is the cause, then `<changing Y>` will make the bug disappear." Show the list to the user before testing any of them — the user often knows which one is most likely from context the agent doesn't have.

## Phase 4 — Instrument

Test one hypothesis at a time. Change one variable per loop iteration. Tag every debug log, print, or breakpoint with a unique token like `[DEBUG-7f3a]` (any short random string works) so Phase 6 cleanup is a single `grep -r '\[DEBUG-7f3a\]'`. Untagged debug output is how `console.log("here")` ships to production.

## Phase 5 — Fix and regression test

Write the regression test at the *correct seam* — the smallest scope where the bug is observable. If the natural seam doesn't exist (the test would have to reach into private implementation details to observe the failure), note this in the PR. A missing seam is a signal that the module has an architectural problem; recommend a follow-up invocation of `architecture-rescue` rather than papering over it with a brittle test.

## Phase 6 — Cleanup and post-mortem

1. `grep -r '\[DEBUG-xxxx\]' .` — every tagged line comes out.
2. Run the original Phase 1 loop one more time. It must still fail on the pre-fix commit and pass on the post-fix commit.
3. Commit the *hypothesis* — the real root cause — in the PR message, not just "fixed bug." Future-you debugging a regression will thank present-you.
4. If a missing seam blocked Phase 5, recommend `architecture-rescue` as a follow-up issue.

## Anti-pattern

> **Forbidden:** Skipping Phase 1. If you don't have a fast deterministic loop, no amount of staring at code will find the bug. Reading code without a loop is guessing with extra steps.

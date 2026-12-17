# Checks for long runs

## Step 6 — Long-run behavioral hygiene (Claude 5 family)

Steps 1–5 make the loop *converge*. This step keeps the **model's behavior** honest over
a long run on the Claude 5 family, where a single turn can run for
minutes and an autonomous run for hours. These are prompt-level additions to the loop's
brief — the harness enforces convergence; these keep the agent from lying, quitting early,
or panicking about context on the way there. Drop-in instruction text and the 5-part
mapping for each are in `model-adaptation/references/long-run-hygiene.md`; wire what the
loop needs:

- **Evidence-backed progress (anti-fabrication).** Instruct the agent to audit each
  progress claim against an actual tool result before reporting it. This is *distinct from*
  guardrail 6: guardrail 6 stops the loop from gaming the mechanical *gate*; this stops the
  model from *narrating* work it never verified. Both matter; neither substitutes.
- **Don't end a turn on a promise.** Deep in a run the model can say "I'll now run X" with
  no tool call, or pause to ask when it already has enough. `/goal` + Stop-hooks catch this
  mechanically (Step 1); add the prompt-level last-paragraph self-check and, for unattended
  runs, the autonomous-operation reminder so the agent doesn't lean on the hook.
- **Show real limits, sized for the task.** Guardrail 2's budget is enforced in the
  harness, outside the model, and that doesn't change. What changed: hiding limits
  leaves the model unable to pace itself, while a too-tight budget shown as a countdown
  makes it ration and hand off. Show the model the honest elapsed time and the allowance
  the harness will enforce, size that allowance for the whole task, and say whether to
  finish fast or use what's available. Drop-in text is in `long-run-hygiene.md` §5.
- **Give unattended loops a way to report a broken task or environment** (missing
  file, failing credential, silent tool failure): a `report_problem` tool or a
  `blocked` entry in the state file that the harness surfaces (§7).
- **Model & effort per iteration.** Effort is the primary intelligence/latency/cost dial: `high`
  default, `xhigh` for the hardest proof/verify steps, `medium`/`low` for routine passes.
  Set it explicitly per iteration rather than relying on the API default.
  Lower effort on the Claude 5 family often beats `xhigh` on prior models — reduce it if a
  loop converges but each iteration runs longer than the work needs. Model tiers the same
  way — pick both per `model-adaptation`'s *Model & effort tiering* policy: workers and
  routine passes tier down, but the fresh-context evaluator (Step 2) stays on the top tier.
- **Send-to-user for verbatim mid-turn output.** A loop otherwise only speaks by *ending*
  its turn for HITL. For long async loops that must surface a deliverable or a direct answer
  *without* stopping, give the agent a client-side `send_to_user` tool plus the elicitation
  line, declared from the loop's first request (changing the tool list mid-run invalidates
  the prompt cache) — never route the model's reasoning through it (that's the `reasoning_extraction`
  refusal landmine; see `model-adaptation`).

The fresh-context evaluator (Step 2) is itself one of these patterns — the guide's
"fresh verifiers beat self-critique" — so it's already wired. Run it on finished work
against the completion criteria (and at any irreversible boundary), not after every
step: per-step reviewers and "double-check" rituals measured as pure cost on Opus 5-era
models (`long-run-hygiene.md` §6).

## Comprehension debt — the human-side stop condition

Steps 1–6 keep the *machine* honest. There is one failure they don't catch,
because it lands on the human, not the loop: a loop that ships correct, green
diffs faster than anyone reads them. Each merge feels like progress, but the
codebase starts moving faster than the team's understanding of it — the tests
pass, yet nobody can say *why* the code is shaped the way it is. That's
**comprehension debt**, and it's the antidote's mirror image of convergence-on-a-
fiction: there the proof was too weak, here the proof was fine but human
understanding silently fell behind. The bill arrives at the next bug, in a module
no one can reason about.

The guardrails don't fix this because it isn't a convergence problem — it's a
review problem. Keep it in check by keeping loops on **small, readable diffs**,
having a human actually read the diff a red→green flip produced (guardrail 6
already asks for this), and — for any substantial or fully agent-driven change —
running a **comprehension quiz before merge**: `find-unknowns` owns that move
(explain the diff and what it touches, then test that you can pass a quiz on the
non-obvious behavior). Autonomy that outruns understanding isn't a faster team;
it's a deferred debugging session.

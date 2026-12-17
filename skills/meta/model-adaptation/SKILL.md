---
name: model-adaptation
version: 1.10.0
description: "Optimize prompts, tool use and effort for new models, hosts or context limits."
requires_claude_code: false
min_plan: starter
compatibility: "Reference/advisory doctrine for Claude, GPT, Gemini, DeepSeek and unknown runtimes. Host tools, provider routing and endpoint effort controls must be observed separately; documentation fetch is optional."
allowed-tools: ["Read", "Grep", "Glob", "Edit", "WebFetch"]
composes_with: ["skill-eval", "skill-writer", "skill-review", "skill-update", "loop-controller", "orchestrator", "use-freellmapi", "use-pxpipe", "claude-api"]
spawned_by: []
---

# model-adaptation

> The toolkit's home for **what changes about your prompts, skills, and scaffolding
> when the underlying model changes** — currently the Claude 5 family
> (Fable 5 + Mythos 5) succeeding Opus 4.x, plus the cross-vendor DeepSeek
> landscape (V4 flash/pro). It advises and audits; it does not
> build. `skill-writer`/`skill-review` enforce the authoring half, `loop-controller`
> the long-run half, and `orchestrator` the multi-agent half — this skill is where
> the *why* and the migration checklist live so those enforcement points stay in sync.

## Start with the session

Calibrate depth with a real check. Start with the goal and acceptance criteria. If the model finds the producer, passes a positive control and handles a counterexample, skip extra process guidance. For a guessed value, show the writer. For a broken integration, supply the actual compiler error or failing call. Retry just the missed check, then rerun the control. Preserve these checks across context limits and model changes. Record what needed intervention before retaining extra instructions.

Apply this to any model, including a newly routed Astra session. Use the user's selected model.
Treat historical model notes below as hypotheses. Tool availability, permissions and the current
task determine the plan. Never switch providers or relax a constraint on the strength of a name.

- Give a capable model the goal, boundaries and a concrete way to verify the result. Let it choose the approach.
- If the first useful check fails, supply the missed constraint and one counterexample. Retry the failing part.
- If context is tight, send one bounded task with the relevant decisions and a verifier. Expand only as needed.
- When tools disappear, re-evaluate the remaining steps. Preserve manual or sequential work and label missing evidence.
- For comparisons, hold the task and checks constant. Compare the resulting artifacts blind, including a no-skill baseline. Record the actual host, tools, outcome and cost when known.

See [the unknown-model guide](references/unknown-model-adaptation.md) for constrained hosts.

## Why this skill exists

Model-adaptation guidance is the kind that rots. It's true only relative to a model
generation, it cuts across every skill, and it has no natural owner — so it survives
as scattered asides ("Fable 5 reroutes flagged agents", a stray `/effort` note) that
drift out of date the moment a new model ships and nobody remembers to reconcile them.
This skill is the single owner. When a new model lands, you update **one** landscape
table here and re-run the migration audit, instead of hunting the toolkit for stale
assumptions. Everything model-specific is quarantined in the *Current landscape*
section below; the patterns are written to outlive it.

Source of record: Anthropic's [Prompting Claude Fable 5](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5)
and [Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices);
for harness structure, [Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/)
(2026-12-08, Bucket D below);
for DeepSeek runs, the [DeepSeek API docs](https://api-docs.deepseek.com/quick_start/pricing/)
and [Thinking Mode](https://api-docs.deepseek.com/guides/thinking_mode/).
Re-fetch these when a new model generation ships — that's the trigger to update this skill.

## The core move: a capability jump means PRUNE, not ADD

The reflex when a stronger model arrives is to write *more* guidance to exploit it.
That reflex is usually wrong. A skill written for a weaker model is a cast made around
that model's failure modes — enumerated do's and don'ts, rigid templates, anti-laziness
nagging, "show your work" instructions. A stronger model has fewer of those failure
modes, so the cast now **constrains** rather than supports it, and Anthropic measures
this as a real *degradation* in output quality, not a wash.

So migration is mostly **subtraction**:

- **A brief instruction now beats an enumeration.** Where you once listed every bad
  behavior by name ("don't survey options, don't over-explain root causes, don't write
  narrating comments…"), one short instruction plus the *reason* now steers the whole
  cluster. Fewer words, better result. (This is why `skill-review`'s long-standing
  anti-pattern — *"Excessive MUST / NEVER / ALWAYS without explaining why"* in its
  audit checklist — was already the right instinct; the newer model rewards it more.)
- **Some old instructions now actively backfire.** The sharpest example: telling the
  model to reproduce, echo, or explain its internal reasoning *in the response* can trip
  a **`reasoning_extraction` refusal** on the Claude 5 family and silently elevate
  fallbacks to Opus. A tactic that helped a prior model now costs you the frontier model.
  See *The refusal landmine* below.
- **Trust defaults before adding a rule.** The migration question is "does the model
  already do this well without being told?" If yes, delete the instruction and let the
  default carry it. Add scaffolding back only where measured behavior needs it.

The opposite is also true in one direction: long *autonomous* runs need **new**
scaffolding the shorter-turn era didn't (async harness, evidence-backed progress, a
send-to-user channel). Subtract the prescription; add the long-run hygiene. See
`references/long-run-hygiene.md`.

## Current landscape (update this section when a new model ships)

Read [the detailed guide](references/model-history.md) when an exact model family matters. Check current capabilities before relying on historical claims.

## The pattern catalog

Read [the detailed guide](references/patterns.md) for targeted changes to skill writing, long runs, multi-agent coordination and tool constraints. Keep a rule only if it protects a requirement or addresses an observed failure.

## Model & effort tiering (the cost doctrine)

Read [the detailed guide](references/effort-and-cost.md) before choosing a provider, effort level or image proxy. Respect the selected model and budget. Check actual tool availability, price and limits before dispatch. Test the target model on the same task before adopting changes.

## Capability handoff (extract an operating manual)

When a stronger model is leaving the plan — or you want a cheaper model to run
with a stronger model's discipline — extract an **operating manual of working
procedures** from the strong model and run it as the cheap model's system
prompt. The mechanic is real but bounded: a manual ports *discipline*, not
*capability* — the prompt-level cousin of the optimizer/target split above.
The hardened extractor (`scripts/extract_operating_manual.py`), an
already-extracted manual (`references/operating-manual.md`, reusable as-is —
on-demand only, never injected into Claude Code sessions), the three
refusal/continuation/framing hardenings, and the corrected cost note live in
**`references/capability-handoff.md`**.

Also reach for this section on **"fable handoff"**, **"capability handoff"**,
**"model leaving plan"**, or **"model is going away"**. These triggers live in
the body rather than the description because the description is held under the
950-char lint band — a body hit still routes here once the skill is open.

## The refusal landmine (read this even if you read nothing else)

For a toolkit that **authors** prompts and skills, the highest-consequence change in the
Claude 5 family is a class of instruction that now causes a **refusal**:

> Instructions that tell the model to **echo, transcribe, or explain its internal
> reasoning as response text** can trigger the `reasoning_extraction` refusal category
> on the Claude 5 family, returning `stop_reason: "refusal"` and silently elevating
> fallbacks to Opus 4.8.

The danger is that a skill-authoring toolkit can bake this into *every* skill it produces
("narrate your reasoning", "show your thinking step by step in the output", "explain your
chain of thought"). If your app needs reasoning visibility, read the structured `thinking`
blocks from adaptive thinking, or surface progress with a send-to-user tool — never ask
the model to reproduce its reasoning in the response. `skill-review` now audits for this;
the full mechanics, the other classifier domains (offensive cyber, bio/life-sciences,
frontier-LLM development), and the fallback configuration are in
**`references/refusal-and-fallback.md`**.

**On DeepSeek the classifier doesn't exist, but the instruction is still wrong.**
Thinking mode already emits the chain of thought in `reasoning_content` (a separate
channel), so asking the model to also narrate its reasoning into the response doubles
output tokens and buries the answer — a cost/quality failure instead of a refusal.
Read `reasoning_content` (or the harness's structured thinking) when you need the
reasoning; and since there is no Opus fallback on DeepSeek, reroute refusals inside
the DeepSeek ladder (toggle thinking, switch flash↔pro). See
`references/deepseek-adaptation.md`.

## When a new model lands: the migration audit

Run this checklist against an existing skill/harness (or the whole toolkit) on a model change:

1. **Re-fetch the guide.** Pull the vendor's current docs — Anthropic's prompting
   guide, or the DeepSeek API docs for a DeepSeek project — and update the *Current
   landscape* table above **and the priced ladder in
   `references/model-effort-tiering.md`** (models, pricing, effort support all age).
   New behaviors = new audit items.
2. **Subtract first.** For each skill, ask per instruction: *does the new model already do
   this well without being told?* If yes, cut it. Rigid templates, anti-laziness nags, and
   long enumerations are the first candidates.
3. **Hunt the refusal landmine.** Run the **audit recipe** in
   `references/refusal-and-fallback.md` — that file owns the canonical grep (don't
   inline a variant here; divergent copies of the sweep are exactly the drift this
   skill exists to prevent). Every hit that routes reasoning to the *response* is a
   refusal risk — rewrite it.
4. **Check the long-run scaffolding.** For any loop/autonomous skill, confirm the
   `references/long-run-hygiene.md` patterns are wired: evidence-backed progress, the
   last-paragraph check, honest resource signals (time + allowance), a final rather than
   per-step verifier, effort selection, send-to-user, report-a-problem.
5. **Check the coordination scaffolding.** For the orchestrator, confirm effort-per-wave,
   async/long-lived subagents, the refusal→fallback contract, and that delegation is
   offered with a reason rather than required (Bucket D).
6. **Run the host audits.** In Claude Code, `/doctor prompt-audit` covers CLAUDE.md and
   skills. For custom harnesses, `/claude-api prompt-audit` covers prompts, tool
   descriptions and skills, and `/claude-api harness-audit` covers harness code (it
   also flags unattended harnesses with no report-a-problem tool). Treat findings as
   candidates to measure, not edits to apply blind, and walk Bucket D for anything the
   audits don't reach (fixed roles, mandatory gates, per-step review).
7. **Re-benchmark, don't assume.** If the skill has a plugin-eval suite, run `skill-eval`
   on the old and pruned versions (Δ is with-skill minus without-skill, under a cap you
   set). Otherwise re-run its `skill-creator` evals with and without the pruned instructions. Keep the cut only if quality holds or improves —
   the model updating its own approach on the fly is often better than the old rule.

## Reference files

- `references/deepseek-adaptation.md` — the cross-vendor DeepSeek landscape: the
  V4 flash/pro family, thinking-mode mechanics (`reasoning_content`, the
  Anthropic-format endpoint, tool-call pass-back), the effort mapping, the
  provider-relative tiering instantiation, the image-proxy status, and the audit
  additions for DeepSeek runs. Read when a project declares DeepSeek, or when
  adapting any skill for DeepSeek execution.
- `references/harness-unhobbling.md` — the nine harness anti-patterns from Anthropic's
  2026-12-08 post with their measured costs, the move for each, the host audit commands,
  and which parts of this toolkit (orchestrator roster, mandatory QE, phase guide) are
  still open against them. Read when auditing any harness, loop or orchestrator.
- `references/refusal-and-fallback.md` — the four Claude 5 classifier domains, the
  `reasoning_extraction` landmine in depth (what trips it, the symptom, the fix, how to
  audit for it), the `stop_reason: "refusal"` contract, and server-side vs client-side
  fallback to Opus 4.8. Read when a skill gets refused, when writing security-agent
  prompts, or when auditing authored skills for the landmine.
- `references/long-run-hygiene.md` — the long-running-agent behavioral patterns with
  drop-in instruction text (verbatim from Anthropic where they published it) and where
  each plugs into `loop-controller`'s 5-part contract: async turns, evidence-backed
  progress, last-paragraph check, honest resource signals (§5), final-check
  verification (§6), the send-to-user and report-a-problem tools, effort tiers, and
  user-facing readability. Read when authoring or migrating any loop.
- `references/model-effort-tiering.md` — the aging half of the tiering doctrine: the
  priced Anthropic ladder (model IDs, $/1M, effort support), the output-token asymmetry
  and billing-surface table, provider-relative instantiation, the current image-proxy
  allowlist (which models pass the glyph sweep today), and how each consumer
  (orchestrator dispatch, Workflow-mode stages, loop-controller Step 6, use-freellmapi,
  use-pxpipe) wires the policy in. Read when assigning model+effort to roles/stages/loops,
  when enabling the image proxy, or when a new model ships and the ladder needs updating.
- `references/gpt-adaptation.md` — OpenAI / GPT runtime adaptation: verified Luna/Sol
  references, reasoning best practices (Markdown/XML allowed, no fake chain-of-thought
  extraction), tool continuations, and catalog-checked model/effort mapping.
- `references/gemini-adaptation.md` — Google Gemini API / Gemini CLI adaptation:
  Interactions vs generateContent thinking signatures, thinking controls, JSON-only
  hook stdout discipline, and prompt mappings.
- `references/unknown-model-adaptation.md` — Unknown-model baseline and safe default
  behavior: never assume Claude outside confirmed Claude sessions; preserve structured
  handoffs, refuse unattended runs without hard external limits, and evaluate against
  measured capabilities.
- `references/cross-vendor-tiering.md` — Cost-aware cross-vendor routing policy (UA-16):
  explicit owner approval required for cross-vendor worker/reviewer routing, clean
  reviewer packets, hard monetary/time limits, and measuring cost per accepted result.

# Model landscape by release

## Current landscape (update this section when a new model ships)

This is the *only* part meant to age. The patterns below it are durable; these facts are not.

| Model | Role today | What to know for adaptation |
|---|---|---|
| **Fable 5** | Frontier (Claude 5 family) | Long-horizon autonomy (multi-day runs), strong first-shot correctness, dispatches parallel subagents readily, high bug-finding recall. Runs safety classifiers (offensive cyber, bio/life-sciences, frontier-LLM development, reasoning-extraction) → can return `stop_reason: "refusal"`. Adaptive thinking only; no extended-thinking budgets; summarized-only thinking output. |
| **Mythos 5** | Frontier sibling (Claude 5 family) | Same family, same prompting patterns and refusal behavior as Fable 5. Everything here that says "Fable 5" applies to Mythos 5 unless a future note says otherwise. |
| **Opus 5 / Opus 5.5** | Current Opus line | Checks its own work unprompted (from Opus 5), so verification rituals are pure cost. Opus 5.5: thinking is always on; instructions to write out reasoning may get the request declined; highly responsive to elapsed time when the harness shows it. (Unhobbling post, 2026-12-08.) |
| **Opus 4.8** | Prior baseline **and the fallback target** | The model a refused Claude 5 request should reroute to (re-check the current fallback target against the Opus 5.5 migration guide). Thinking was off by default here; prompts/skills tuned for it are the ones this skill helps you prune. |

### DeepSeek landscape (cross-vendor entry)

The toolkit also runs under DeepSeek models — the 2026-08-03 deep-dive vendor review
(DV-1–DV-5) was a Freebuff/DeepSeek session, and this is the first vendor this skill
covers besides Anthropic. The aging facts (pricing, model versions, effort mapping)
live in `references/deepseek-adaptation.md`; the durable shape is here:

| Model | Role today | What to know for adaptation |
|---|---|---|
| **deepseek-v4-flash** | Cheap tier | Non-thinking + thinking modes; tool calls, JSON output, Anthropic-format endpoint (`api.deepseek.com/anthropic`). Cache-hit input is ~30× cheaper than cache-miss — prompt-cache hits are the dominant cost lever. |
| **deepseek-v4-pro** | Top tier | Same feature set, stronger reasoning; the reasoning-gate tier. 1M context / 384K max output across the family. |

On DeepSeek the capability dial is **thinking mode + effort** (`none/low/high/max`;
`xhigh` and `medium` both map to `high`), not a model switch — and the chain of
thought arrives in `reasoning_content`, a separate channel from the answer. There is
**no `reasoning_extraction` refusal classifier** and **no Opus fallback**: refusals
retry inside the DeepSeek ladder (toggle thinking, switch flash↔pro). Body triggers
that route here but stay out of the description (lint band): **"deepseek-reasoner"**,
**"R1"**, **"V4"**, **"thinking mode"**, **"cross-vendor run"**.

When "the next model" (a Mythos successor, an Opus 5, a DeepSeek V5) arrives:
re-fetch the vendor's current docs, update this table **and**
`references/deepseek-adaptation.md`, and run the *migration audit* at the bottom.

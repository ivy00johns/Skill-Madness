# Model selection and image proxies

## Model & effort tiering (the cost doctrine)

Buckets B and C treat *effort* as the primary capability dial. This section is the
fuller doctrine — **model and effort chosen together, per task, not per project** —
and it is canonical here: `orchestrator` (per-role dispatch and Workflow-mode
stages), `loop-controller` (Step 6), and `use-freellmapi` point at this section
rather than restating it.

**The principle.** Cost leaks when a premium model does bulk work — fan-out
crawls, boilerplate, mechanical edits, first drafts — that a cheaper model in
the same family does just as well. Reserve the top tier for the load-bearing
reasoning: architecture/contract design, adversarial verification, final
synthesis, hard debugging. Two dials on the same call: `model` (the cheapest
tier that clears the task's quality bar) and `effort` (`low`→`max`; lower it for
routine passes, raise it only for the hardest reasoning). Output tokens cost
~5× input across the Anthropic family, so moving bulk work down a tier and
trimming output dominate every other cost lever.

**The provider-relativity rule (load-bearing).** Single-provider is the default,
not automatic Anthropic. Observe endpoint, actual routed model and supported controls
separately from host capabilities. Cross-provider review is permitted only with explicit
provider/privacy/budget consent under `references/cross-vendor-tiering.md`:

- **Default = Anthropic-native.** The ladder is Haiku → Sonnet → Opus → Fable,
  plus the effort dial. Read a project's declared provider from
  `.claude/profile.yaml`; absent that, use this ladder only in confirmed native Claude
  sessions. Otherwise record unknown and read `references/unknown-model-adaptation.md`.
- **GPT / Gemini / unknown.** Read the matching reference on demand; select from the
  approved live catalog, omit unsupported effort/thinking knobs and preserve opaque
  continuation items. No account entitlement or current price is inferred.
- **DeepSeek-native.** The ladder is `deepseek-v4-flash` → `deepseek-v4-pro`,
  with thinking mode + effort (`none/low/high/max`) as the dial within each.
  Full facts in `references/deepseek-adaptation.md`.
- **The doctrine is a shape** — cheapest-that-clears-the-bar for grunt work, top
  tier for the reasoning gate — instantiated with whatever single provider the
  project actually runs on, staying inside that provider's own ladder.
- **FreeLLMAPI is an explicit aggregating carve-out** (see `use-freellmapi`): it
  deliberately aggregates free provider tiers behind one endpoint, the scarce
  resource is rate/quota rather than dollars, and the aggregation *is* the ladder.

**Task → tier map** (the durable part; the priced ladder lives in the reference):

| Task class | Examples | Model | Effort |
|---|---|---|---|
| **Mechanical / high-volume** | file transforms, migration edits, formatting, lint-fix application, boilerplate, broad research crawl, first drafts | Haiku, or Sonnet if it needs light reasoning | low/medium (none on Haiku) |
| **Standard implementation** | feature code, test authoring, straightforward role-agent build work | Sonnet | medium/high |
| **Load-bearing reasoning** | architecture & contract design, adversarial verification / fresh-context evaluator, final synthesis, hard debugging, ambiguity resolution | Opus or Fable | high/xhigh (max only when correctness ≫ cost) |

On a DeepSeek project the same map instantiates as: `deepseek-v4-flash` with
thinking off for mechanical work, flash/pro with thinking on for standard
implementation, `deepseek-v4-pro` with thinking high/max for load-bearing
reasoning — the two-model family *is* the ladder.

**The optimizer/target split.** When one model *authors or optimizes* an
artifact (a skill, a prompt, a config) that another model then *executes
under*, tier by **role**, not just task difficulty: author/optimize/review on
the strong tier, execute/validate on the cheap tier. microsoft/SkillOpt's
cross-model study measured why this is the economical direction — the same
optimized skill gained roughly **2× more** on a weaker execution model (more
headroom), so "cheap deployed target + one strong optimizer" beats "strong
everywhere." Detail in `references/model-effort-tiering.md`.

**Guardrails:**

- **No `effort` param on Haiku 4.5** — the API returns a 400. Tier down to
  Haiku *or* dial effort down, not both.
- **DeepSeek effort semantics differ.** The API maps `xhigh`→`high` and
  `medium`→`high`; emit `none/low/high/max` (`none` = thinking off), and don't
  bother with `xhigh`. Thinking mode ignores `temperature`/`top_p`/penalties
  (accepted, no effect).
- **Don't reflexively `max`.** On the Claude 5 family `high`/`xhigh` is the
  sweet spot, and `low` effort often matches or beats prior-generation
  `xhigh`/`max` — so `low`/`medium` is the correct setting for routine work,
  not a compromise.
- **Pin `model` on every supported spawn; pass only supported `effort` controls.**
  Per-agent defaults resolve to the *session-start* model, which goes stale the
  moment the user runs `/model` — the subagent-model footgun. This deliberately
  overrides the Workflow tool's generic "omit `opts.model` by default" guidance.
- **Conciseness ≠ reasoning suppression.** Output-trimming (`caveman`-style) is
  fine; instructing the model to expose its reasoning in the response trips the
  `reasoning_extraction` refusal (see the landmine below).

The priced Anthropic ladder (model IDs, $/1M, effort support), the
billing-surface table, provider-relative instantiation, and the per-consumer
wiring live in **`references/model-effort-tiering.md`** — like the *Current
landscape* table above, its model and pricing facts age; update both when a new
model ships.

## Image-proxy model allowlist

`use-pxpipe` puts an image proxy in front of a session: the bulky, re-sent parts
of every request are rendered into dense PNGs, because image tokens are priced by
pixel area rather than characters. That only works if the model behind the proxy
can actually *read* the render — and a model that misreads dense glyphs doesn't
error, it produces **confident wrong answers from garbled input**. Because the
failure is silent, the gate is governed here, in one place, fail-closed:

- **Only allowlisted models may sit behind an image proxy.** An unlisted or
  newly released model defaults to *not allowed*, no matter how capable it is
  otherwise — read fidelity on dense renders is a distinct, measured property.
- **A model earns its slot by passing pxpipe's ~20-call glyph sweep** — cheap,
  minutes of work. Re-run it on every model release, the same trigger that
  updates the *Current landscape* table above.
- **This axis is independent of the tiering ladder.** A model can be exactly the
  right execution tier per the optimizer/target split above and still be barred
  from the proxy. Choose model + effort from the tiering doctrine, then check
  this allowlist before enabling the proxy — two separate gates.

The current allowlist — which models pass today and their measured read rates —
ages with the model generation, so it lives with the other aging facts in
**`references/model-effort-tiering.md`** (*Image-proxy allowlist — current
state*). `use-pxpipe` treats that list as its safety gate: it owns the wiring,
this skill owns the policy.

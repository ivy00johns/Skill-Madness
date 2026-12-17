# Patterns for model migrations

## The pattern catalog

Each pattern: what changed, the toolkit move, and where it's enforced so it can't drift.
Depth lives in the two reference files; this is the map.

### Bucket A — Authoring hygiene (enforced in `skill-writer` / `skill-review`)

| Pattern | What changed | The toolkit move | Enforced in |
|---|---|---|---|
| **Prune over-prescription** | Prior-model prescription degrades Claude 5 output | On migration, delete enumerations/rigid templates the model no longer needs; keep the *why*, drop the MUSTs | `skill-review` anti-pattern checklist (*"Excessive MUST/NEVER/ALWAYS"*, *"Overly rigid templates"*) — now flagged as a **model-driven** re-review trigger, not just static smell |
| **Reasoning-extraction refusal** | Telling the model to narrate/echo its reasoning as response text now trips a refusal | Never instruct "show your thinking / explain your reasoning in the output"; read structured `thinking` blocks or use a send-to-user tool instead | `skill-review` audit checklist (new anti-pattern) → detail in `references/refusal-and-fallback.md` |
| **Brief instruction > enumeration** | One instruction + the reason steers a whole behavior cluster | Prefer a short "why" over naming every behavior; the same goes for the *description* field: a few precise trigger phrases beat an exhaustive list | `skill-review` audit checklist (*"Excessive MUST/NEVER/ALWAYS"* + the prior-model over-prescription trigger); `references/long-run-hygiene.md` has the drop-in brevity instruction |
| **Give the reason, not only the request** | The model connects the task to context better when it knows intent | Already a scored `skill-review` rubric dimension (*"explains WHY, not just WHAT"*) — the Claude 5 family rewards it more | `skill-review` deep-review rubric |

Over-enumeration is now wrong in both slots. In the body it is the prescription that
degrades the newer model. In the frontmatter `description` it burns the host's shared
skill-listing budget (Claude Code: 1% of the context window), and over budget the host
cuts descriptions back to bare names. Describe the trigger with a few precise phrases
(≤400 chars, DR-1); keep the body's behavioral instructions brief and explained.

### Bucket B — Long-running agents (enforced in `loop-controller` / the loops)

Full drop-in instructions and where each plugs into the 5-part loop contract:
**`references/long-run-hygiene.md`**. Summary:

| Pattern | What changed | The toolkit move |
|---|---|---|
| **Longer turns by default** | A single request can run minutes; autonomous runs, hours | Structure harnesses to check **asynchronously** (scheduled/poll), not block; lengthen timeouts; add progress indicators |
| **Ground progress claims** | Long runs can emit *fabricated* status reports | Instruct: audit each progress claim against an actual tool result before reporting it (distinct from the anti-*gamed-gate* rule loops already have) |
| **Don't end a turn on a promise** | Deep in a run, the model can say "I'll now run X" with no tool call, or pause to ask when it has enough | Add a last-paragraph self-check + an autonomous-operation reminder to the loop prompt |
| **Real resource signals** | Hidden limits leave the model unable to pace; a too-small budget shown as a countdown makes it ration and hand off | Show honest elapsed time and the enforced allowance, sized for the whole task; say "finish fast" or "use what's there"; the harness still enforces the cap |
| **Final completion check** | Fresh verifiers beat self-critique, but per-step reviewers now measure as pure cost | `loop-controller`'s fresh-context evaluator, run on finished work against completion criteria (plus irreversible boundaries), not after every step |
| **Report-a-problem channel** | Unattended agents work around a broken environment instead of saying so | Give unattended loops a `report_problem` tool or a surfaced `blocked` state entry |
| **Send-to-user tool** | Long async agents need to surface verbatim content mid-turn | Give the agent a client-side `send_to_user` tool + elicitation language |
| **Effort as the primary dial** | Effort trades intelligence/latency/cost; low effort on Claude 5 can beat xhigh on prior models | Pick effort per task: `high` default, `xhigh` for the hardest, `medium`/`low` for routine |

### Bucket C — Multi-agent coordination (enforced in `orchestrator`)

| Pattern | What changed | The toolkit move | Enforced in |
|---|---|---|---|
| **Async, long-lived subagents** | Fable 5 dispatches subagents readily; blocking on the slowest one wastes its strength | Prefer async orchestrator↔subagent comms and long-lived subagents (cache reuse) over a strict block-on-every-reply relay, where the build allows | `orchestrator` coordination rules + its `references/workflow-orchestration.md` |
| **Effort per wave/role** | Effort is the main capability dial, not just the ultracode switch | Set `xhigh` for the hardest agent (contracts, adversarial verify), `low`/`medium` for routine (docs, mechanical edits) | `orchestrator` runtime section |
| **Refusal reroute contract** | A flagged agent returns `stop_reason: "refusal"` and reroutes to Opus 4.8 | Treat as expected routing; **configure** the server/client fallback rather than assuming it; note the security-agent implication | `orchestrator` + `references/refusal-and-fallback.md` |
| **State the boundaries / don't over-refactor at high effort** | At high effort the model may tidy/refactor beyond the ask, or act when only asked to assess | When the ask is a question or a "thinking out loud", the deliverable is the assessment — report and stop; scope refactors to the task | `orchestrator` coordination rules |

### Bucket D — Harness unhobbling (enforced in `orchestrator` / `loop-controller` / `skill-review`)

Anthropic's [Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/)
(2026-12-08): structure that once patched a model limit becomes a ceiling once the model
outgrows it. Nine anti-patterns: **verification rituals**, **per-step reviewers**,
**reasoning scaffolds**, **fixed process rules**, **narrow tools**, **mandatory delegation
and fixed roles**, **undersized budgets**, **no sense of time**, and **boosters**
(IMPORTANT/MUST/CRITICAL; raise effort before adding words). The move in each case is
the goal, the why and completion criteria, with one final check. Keep hard limits as
backstops and keep narrow tools or gates that enforce a real boundary. Measurements,
per-pattern moves and the map onto this toolkit's own structure (orchestrator roster,
mandatory QE, phase guide) are in **`references/harness-unhobbling.md`**.

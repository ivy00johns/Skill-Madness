# Harness unhobbling — the nine anti-patterns

Source: [Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/)
(Lance Martin, Anthropic, 2026-12-08). Read when auditing a harness, loop, orchestrator
or skill for structure the current model no longer needs. `SKILL.md` Bucket D is the
summary; this file holds the measurements and the per-pattern move.

Structure that once patched a model limit becomes a ceiling
when the model outgrows the limit. Anthropic's numbers come from a toy support-desk
benchmark and are illustrative, so treat them as direction rather than law, and
re-measure before cutting anything load-bearing.

| Anti-pattern | What Anthropic measured | The toolkit move | Enforced in |
|---|---|---|---|
| **Verification rituals** ("double-check your work") | Re-lookup after every refund or escalation: +23% cost, no accuracy gain | Cut the instruction; check finished work against completion criteria | `skill-review`; `long-run-hygiene.md` §6 |
| **Per-step reviewers** | Reviewer on every tool call: +89% cost, no gain | One final fresh-context check (`/goal`, dynamic workflows); keep gates only at irreversible boundaries | `loop-controller` Step 2; `orchestrator` wave gates |
| **Reasoning scaffolds** (`<brainstorm>`, "think" tools, "write out your reasoning") | Mostly redundant since interleaved thinking; on Opus 5.5 may get the request declined | Same as the refusal landmine in `SKILL.md`: delete them | `skill-review`; `references/refusal-and-fallback.md` |
| **Fixed process rules** | Claude Code cut >80% of its system prompt with no eval loss | Give the goal, the why and completion criteria; prescribe steps only where order or completeness matters; each kept rule says when it applies and why | `skill-review`; `orchestrator` phase guide |
| **Narrow tools** | Single-purpose tools cap what a strong model can do | Prefer general tools with simple interfaces (shell, SQL, files); keep narrow ones that enforce a boundary or test as useful | `skill-review` (`allowed-tools` audit, DR-8) |
| **Mandatory delegation / fixed roles** | Requiring a specialist (rather than offering one): +55% cost from duplicated lookups | Say *when* delegation pays; let the lead split work by the context each part needs; avoid roles that mirror an org chart | `orchestrator` roster + team sizing |
| **Undersized budgets** | 6k-token shift budget: late tickets resolved fell to 41% (100% at 40k) | Size the budget for the task and show it honestly; keep the hard cap as a backstop | `loop-controller`; `long-run-hygiene.md` §5 |
| **No sense of time** | Without a clock the model starts work it can't finish or stops early | Show elapsed and remaining time; Opus 5.5 paces itself and its subagents with it | `long-run-hygiene.md` §5 |
| **Boosters** (IMPORTANT / MUST / CRITICAL) | "Be extra careful": +11% cost from extra checks | Remove them; if work looks shallow, raise effort before adding words | `skill-review` (*"Excessive MUST/NEVER/ALWAYS"*) |

Two things are explicitly *kept*: hard limits as backstops (iteration caps, cost caps,
HITL before irreversible actions), and narrow tools or gates that enforce a real
boundary. What goes is structure whose only job was to compensate for the model.


## Running the audits

- Claude Code: `claude update`, then `/doctor prompt-audit` (CLAUDE.md and skills).
- Custom harnesses on the Claude Platform: `/claude-api prompt-audit` (prompts, tool
  descriptions, skills) and `/claude-api harness-audit` (harness code).
- Anthropic's own run: on a benchmark with eight planted anti-patterns, applying the
  audits cut cost per ticket by about 23% and raised accuracy about 0.8 points. Run
  evals before and after, and compare score and cost.

## Mapping onto this toolkit

| Toolkit structure | Bucket D pattern it may match | Status |
|---|---|---|
| `orchestrator` "QE agent is mandatory — always spawn one" | Mandatory delegation | Open (UH-2): the independent check is sound; the *always spawn a role* framing is the question |
| `orchestrator` ten fixed roles + exclusive file ownership | Fixed roles | Open (UH-3): ownership is a real boundary (keep); the fixed roster is the candidate |
| `orchestrator` 14-phase playbook | Fixed process rules | Open (UH-4) |
| `orchestrator` per-wave gates | Per-step reviewers | Open (UH-2): keep gates that guard irreversible steps |
| `loop-controller` guardrail stack (caps, budget, no-progress) | — | Kept: hard backstops |
| Loops hiding the budget countdown | Undersized budgets / no sense of time | Revised 2026-12-08 (`long-run-hygiene.md` §5) |
| Periodic fresh-context verifier | Per-step reviewers | Revised 2026-12-08 (§6) |
| No report-a-problem channel in unattended loops | Unattended runs | Added 2026-12-08 (§7) |

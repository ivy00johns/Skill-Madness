# Audit Checklist

Quick-reference checklist for every per-skill and ecosystem-level check `skill-review` runs. Each item maps back to a phase in the SKILL.md process.

## Per-Skill Checks

Run these for every skill in scope. In Mode A (bulk) they roll up to PASS / WARN / FAIL. In Mode B (deep dive) each one feeds the rubric score in `deep-review-rubric.md`.

### Frontmatter

- [ ] `name` field present, kebab-case, ≤64 chars
- [ ] `name` starting with `claude-` or `anthropic-` (reserved by Anthropic) — **WARN**, not FAIL. Acceptable when the skill targets the corresponding Anthropic product and the exception is documented in the skill body (e.g., `claude-design-brief` for Claude Design). Confirm the documented exception exists before clearing the warning.
- [ ] `name` matches the directory name
- [ ] `version` field present (top-level), valid semver
- [ ] `description` field present
- [ ] No `<` or `>` anywhere in the frontmatter block — **FAIL** (security rule)
- [ ] Description starts with an action verb
- [ ] Description length ≤400 characters (target) and ≤1024 (hard ceiling — **FAIL** if exceeded)
- [ ] Description follows the `[What] + [When] + [Capabilities]` anatomy
- [ ] Agent role skills have an `owns` block with `directories`, `patterns`, `shared_read`
- [ ] `allowed-tools` (hyphen, canonical) is appropriate for the skill's function. `allowed_tools` (underscore) still accepted as deprecated alias — flag as WARN
- [ ] `compatibility` field is present for skills with host/tool requirements (recommended, not required)
- [ ] `metadata` is a nested object if present (author, category, tags, mcp-server)
- [ ] `composes_with` references existing skills
- [ ] `spawned_by` references existing skills
- [ ] `argument-hint` present if the skill takes an argument

### Body Structure

- [ ] Body ≤5,000 words (Anthropic guideline) — WARN past this
- [ ] Body ≤500 lines (this repo's rule of thumb: anything past ~200 should probably move to references) — WARN past this
- [ ] Heavy skills (`orchestrator`, `ui-ux-pro-max`, `repo-deep-dive`) may exceed both — note as accepted divergence rather than flag
- [ ] Has a role/purpose statement
- [ ] Has a process or steps section
- [ ] Uses imperative voice ("Read the file" not "The file should be read")
- [ ] References are linked from the body with "when to read" guidance

### References

- [ ] All referenced files exist
- [ ] References linked from the body with explicit "when to read" guidance
- [ ] No reference files >300 lines without a table of contents
- [ ] No orphan reference files (exist but never linked from any SKILL.md)

## Ecosystem-Level Checks

Run these once across the full inventory in Mode A.

### Ownership

- [ ] No two agent roles share `owns.directories` entries
- [ ] No `owns.directories` conflicts with the v1.1 resolved conflicts table
- [ ] Directory ownership takes precedence over pattern ownership
- [ ] performance-agent carve-out of `tests/performance/` from qe-agent is respected

### Cross-References

- [ ] All `composes_with` targets exist
- [ ] All `spawned_by` targets exist
- [ ] No circular `composes_with` chains (A→B→A)
- [ ] `spawned_by` is reciprocal where expected (A spawns B → B.spawned_by includes A)

### Coverage

- [ ] All roles described in `CLAUDE.md` and `skills/orchestrator/references/file-ownership.md` have skill implementations
- [ ] All workflows the orchestrator phase-guide depends on have skill implementations
- [ ] Contract types (OpenAPI, AsyncAPI, Pydantic, TypeScript, JSON Schema) all have templates

### Consistency

- [ ] Version numbering convention consistent (all start at 1.0.0 or follow semver from there)
- [ ] Author field consistent across skills
- [ ] License field consistent across skills
- [ ] `requires_agent_teams` declared where agent team features are used
- [ ] `requires_claude_code` declared where CLI features are used

## Anti-Pattern Checklist

Flag any of these in Mode B; aggregate counts in Mode A.

- [ ] Hardcoded project details (paths, names, URLs specific to one project)
- [ ] Excessive MUST / NEVER / ALWAYS without explaining why
- [ ] Duplicate content between SKILL.md body and references
- [ ] Overly rigid templates that leave no room for adaptation
- [ ] Instructions that fight against the LLM's natural behavior without justification
- [ ] Style-over-substance rules (mandating comment formats, variable naming) without practical impact
- [ ] "Kitchen sink" — trying to do too many things in one skill
- [ ] Assuming tools or environment features that aren't declared in `allowed-tools`, `compatibility`, or `requires_*`

### Model-adaptation anti-patterns (Claude 5 family)

These check whether a skill is written for the model actually running it. See the
`model-adaptation` skill for the full rationale and the migration audit.

- [ ] **Reasoning-extraction refusal risk (high severity).** Instructs the model to
  reproduce, echo, transcribe, or narrate its internal reasoning **in the response**
  ("show your thinking step by step in the output", "narrate your reasoning", "explain
  your chain of thought before answering"). On the Claude 5 family (Fable 5 / Mythos 5)
  this can trip the `reasoning_extraction` refusal category and *silently* elevate
  fallbacks to Opus 4.8 — so the skill quietly loses the frontier model. Flag every hit
  that routes reasoning to the response; a skill *doc* explaining "why" to the human, or
  an instruction to *think* internally without emitting it, is fine and stays. Rewrite
  risky hits to read structured `thinking` blocks or use a send-to-user tool. Sweep
  with the **audit recipe** in `model-adaptation/references/refusal-and-fallback.md`
  — that file owns the canonical grep (inlined variants of it drift; one already did).
- [ ] **Prior-model over-prescription.** The over-prescription smells above (excessive
  MUST/NEVER, overly rigid templates, fighting natural behavior) are *also* a
  model-migration signal: a stronger model needs less scaffolding, and prescription that
  helped a weaker model now measurably degrades output. On a skill that predates the
  current model, treat a dense enumeration of behaviors as a **prune** candidate — one
  brief instruction plus the *why* usually replaces the list. The same holds for the
  frontmatter `description`: a few precise trigger phrases, ≤400 chars, because the
  host's skill listing is budgeted and long descriptions get cut to bare names (DR-1).
- [ ] **Anti-laziness nagging on a model that doesn't need it.** A `## Performance Notes`
  / "do not truncate, produce it in full" block is a prior-model tactic; on the Claude 5
  family output laziness is far less common, so keep the block only where a *measured*
  truncation failure exists for this skill, not by default.
- [ ] **Harness scaffolding the model outgrew** (Anthropic's 2026-12-08 unhobbling
  post; detail in `model-adaptation/references/harness-unhobbling.md`). Flag:
  "double-check / re-verify after each step" rituals; a reviewer or evaluator run after
  every step rather than once on finished work; delegation the skill *requires* rather
  than offers with a reason; fixed step sequences where order doesn't matter; boosters
  ("be extra careful", IMPORTANT/CRITICAL) standing in for an effort setting; and, for
  loops, hidden or starvation-sized budgets, no visible time, or no way for an
  unattended run to report a broken environment. Don't flag hard backstops (caps, HITL
  before irreversible actions) or gates and narrow tools that enforce a real boundary.
- [ ] **Cross-vendor (DeepSeek) hygiene.** The skill targets a declared DeepSeek run but
  emits Anthropic-only mechanics: `claude-*` model IDs as required tiers, `xhigh`/`medium`
  effort (DeepSeek maps both to `high`), a "reroute to Opus" fallback, or an instruction
  to narrate reasoning into the response (wrong on DeepSeek for cost/answer quality, not
  refusal). See `model-adaptation/references/deepseek-adaptation.md` — its audit section
  owns the sweep.

### Writing-craft checks (CB-2 — mattpocock `writing-great-skills` doctrine)

Applied per skill in deep-review mode; each is a checked rule, not advice:

- [ ] **Leading-word anchor.** Does the skill hang its behavior on one strong
  pretrained concept ("adversarial", "triage", "postmortem"), or does it restate
  a multi-part definition across three or more sites that should collapse to a
  single anchoring token? Flag the restatement sites and propose the anchor.
- [ ] **No-op sentences.** Flag any line the model already obeys by default
  ("be helpful", "write clean code", "consider edge cases") and recommend
  deleting the **whole sentence** — trimming a no-op produces a shorter no-op,
  not signal.
- [ ] **Positive-prompting lint.** Flag bare prohibitions ("don't X") that leave
  the replacement behavior unstated; recommend restating as the target behavior
  with the reason ("do Y because Z"). Exception: deliberately-named *Forbidden:*
  anti-patterns, where the forbidden form is the anchor — those stay.

## Bulk Scoring Quick Reference

For per-skill scores in the Mode A report, use simplified triage:

| Score | Meaning |
|-------|---------|
| PASS | No issues found |
| WARN | Minor issues, functional |
| FAIL | Issues that affect functionality or ecosystem integrity |

Mode A doesn't deep-score dimensions — that's Mode B's job. It flags pass / warn / fail for triage.

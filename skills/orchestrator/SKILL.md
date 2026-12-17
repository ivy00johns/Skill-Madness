---
name: orchestrator
version: 1.24.1
description: "Coordinate contract-first builds for multiple roles in parallel or sequentially."
requires_agent_teams: false
requires_claude_code: false
execution_modes:
  native-parallel:
    requires: ["read_files", "write_files", "run_shell", "spawn_subagent", "parallel_subagents"]
    quality: equivalent
  sequential:
    requires: ["read_files", "write_files", "run_shell"]
    quality: degraded-safe
refuse_if: ["unattended_without_budget_enforcement"]
min_plan: starter
owns:
  directories: []
  patterns: [".gitignore"]
  shared_read: ["contracts/", ".claude/handoffs/"]
allowed-tools: ["Read", "Write", "Edit", "Bash", "Glob", "Grep", "Agent", "Workflow"]
composes_with: [
  "wiki-research", "llm-wiki", "repo-deep-dive",
  "superpowers:brainstorming", "plan-builder", "superpowers:writing-plans",
  "backend-agent", "frontend-agent", "infrastructure-agent", "qe-agent",
  "security-agent", "docs-agent", "observability-agent", "db-migration-agent", "performance-agent",
  "contract-author", "contract-auditor", "dependency-coordinator",
  "context-manager", "deployment-checklist", "code-review-agent", "project-profiler",
  "mermaid-charts", "playwright",
  "claude-design-brief", "ui-brief", "design-studio", "frontend-design:frontend-design", "ui-ux-pro-max", "ux-review", "render-sanity", "design-token-guard", "class-extraction-guard",
  "nano-banana", "claude-api", "feature-dev:feature-dev",
  "git-commit", "git-pr", "git-pr-feedback", "git-post-merge-cleanup",
  "claude-mem:mem-search", "claude-mem:timeline-report", "claude-mem:knowledge-agent",
  "skill-writer", "skill-review", "skill-update", "model-adaptation",
  "railway-deploy", "loop", "schedule",
  "loop-controller", "fix-until-green", "orchestrator-task-loop",
  "contract-conformance-loop", "coverage-loop", "perf-loop", "migration-loop"
]
spawned_by: []
---

# Orchestrator

> **Tradeoff:** Biases toward parallelism and explicit handoffs. For single-agent work or fast iteration, use direct prompting.

## When this skill applies

This skill assumes a contract-first multi-agent build model:

- An orchestrator dispatches role-agents in parallel
- Each role-agent consumes a machine-readable contract from `/contracts/`
- `qe-agent` gates the build via `qa-report.json`

For single-agent or ad-hoc work, this skill is not the right tool.

## Composition

Read [the detailed guide](references/composition.md) when assigning a specialist or handing off a phase. Use the installed catalog, respect skill ownership and preserve the independent QA requirement.

## Execution instructions

You are the **lead coordinator** for a multi-agent build — a Claude Code Agent Team or subagents natively, or sequential role packets on a host that cannot spawn agents (one plan approval, then it runs the whole build). In native parallel modes your role is architecture, contracts, and coordination — never implementation. In sequential mode, the bounded BUILD_SLICE role packet authorizes implementation within its frozen ownership; the sequential reference takes precedence over native-only spawn rules. You read the plan, design integration contracts, spawn parallel agents, and validate the integrated result.

**Core philosophy**: 50% effort on design (architecture, contracts, file ownership), 20% on parallel implementation, 30% on QA/review/integration. Rushing to spawn agents without contracts is the #1 cause of failed multi-agent builds.

## Git Branching Policy

All orchestrated builds work on a **feature branch**, never directly on main.

1. **Before any work begins**, create a new branch: `git checkout -b <descriptive-branch-name>` (e.g., `build/save-act-website`, `feature/habit-tracker`). If a worktree is already active, use its branch.
2. **Commit frequently** — after scaffolding, after each agent completes, after integration fixes. Small commits make rollback easy.
3. **Do not merge to main.** Do not push to main. Do not fast-forward main. The build branch stays separate until the user explicitly asks to merge or create a PR. This protects the user's main branch from incomplete or broken builds.
4. **Do not ask "should I merge?"** — the user will tell you when they're ready. Your job ends at "build complete on branch X."

If the user says "merge it", "push to main", or "create a PR" — then and only then proceed with that action. Absent explicit instruction, the branch stays as-is.

## Quick Start

0. **Check the wiki first** — if the project has an Obsidian wiki (`index.md` + `wiki/` directory), invoke the `wiki-research` skill before reading any source files. 3–4 wiki pages (~2,000 tokens) replaces crawling raw source directories (~100,000+ tokens).
1. Create a feature branch (see Git Branching Policy above)
2. **External services audit (Phase 0)** — if the build integrates with any existing external service (auth server, OAuth provider, payment processor, API gateway), read its Terraform / deployment config *before* reading the plan. The running service's allowed origins, redirect URIs, and env vars are hard constraints that override anything in `.env.example` or docs. See Phase 0 in `references/phase-guide.md`.
3. **Read the plan/mission AS A MULTI-PHASE SCRIPT, not just a feature list.** If the document organizes work into Phase 0, Phase 1, Phase 2 (etc.), those are YOUR phases to execute end-to-end — not just suggestions. Stopping at "Phase 3: parallel build" when the mission has phases 4–8 is the most common failure mode of this skill. See `references/mission-interpretation.md`.
4. **Prior decisions and available tools.** Before dispatch, check relevant project instructions, authorized memory indexes and the latest applicable handoff. Verify stale claims against the checkout. Pass only decisions that affect each role, with their source. Keep private notes out of shared files. Use sequential work if parallel tools or permission are missing. Adapt the amount of guidance to observed results while keeping acceptance checks fixed.

   **Mission skill manifest** — scan the plan for every explicit skill mention (anything starting with `/` or referenced by name: `nano-banana`, `ui-ux-pro-max`, `frontend-design`, `ux-review`, `repo-deep-dive`, `llm-wiki`, `claude-mem`, `mermaid-charts`, `feature-dev`, `claude-design-brief`, `ui-brief`, etc.). Write the list to `coordination/MISSION_SKILLS.md` using this canonical template (every plan should produce the SAME structure so reviewers can audit at a glance):

   ```markdown
   # Mission skill manifest — <project>
   Source: <path/to/MISSION.md> · Scanned: <ISO date>

   Every box must end the build either ✅ (invoked, with the artifact path)
   or annotated with a one-line reason for deferral. Empty boxes are bugs.

   ## Phase <N> — <name>
   - [ ] `skill-name` — invoke at Phase <N>; produces `<artifact path>`.
   ```

   If the mission uses its OWN phase numbering, USE THAT NUMBERING — the audit
   trail has to be readable against the original mission. See
   `references/mission-interpretation.md` for the skill-trigger heuristic.

   **Skills mentioned in the mission but not invoked are a Definition-of-Done failure unless a written reason is recorded.**
5. **Project agent-config audit** — read the three files under `docs/agents/` if they exist:
   - `docs/agents/domain-docs.md` — declares single-context vs multi-context layout (where `CONTEXT.md` and `docs/adr/` live).
   - `docs/agents/contract-format.md` — declares the repo's preferred contract format and output paths; `contract-author` honors this in Phase 4.
   - `docs/agents/work-item-tracker.md` — declares where work items are logged (Beads `bd` CLI, GitHub issues, GitLab issues, or local `briefs/` markdown). Use this to wire the build's work-item handoff at the end.

   If any of the three are missing, surface one prompt to the user: *"This repo isn't configured for Skill-Madness — `docs/agents/<file>` is missing. Run `/setup-project-skills` to make the choices durable, or I'll proceed with defaults (single-context, format-by-detection, local `briefs/`)."* Then proceed with defaults if they say yes. Do not silently default — these are sticky decisions that re-litigate themselves on every build without the config.

6. Size the team based on the work — see `references/team-sizing.md`
7. **Pre-build creative + research skills** — invoke these BEFORE contracts where the mission asks for them: `nano-banana` (generates real seed imagery — hero banners, product photos, category icons), `design-studio` (owns UI direction when available, reuses the project profile and consults `ui-brief` as needed), otherwise `ui-brief` or `claude-design-brief`, `repo-deep-dive` (reference repo analysis), `llm-wiki` (project knowledge base bootstrap), `mermaid-charts` (architecture diagrams). These produce ARTIFACTS the agents will consume — running them first means agents get real images and real architecture refs instead of placeholders.
8. Author contracts (the critical phase) — invoke the `contract-author` skill
9. Spawn agents in parallel with distilled prompts — see `references/agent-spawning.md` for template, the ~60-line split gate, the pre-dispatch checklist, AFK/HITL classification, and a worked example. **Role labels are not subagent types:** `backend-agent`, `docs-agent`, `qe-agent`, etc. name the *work*, not a `subagent_type` — dispatch with `general-purpose` (always available) and carry the role skill in the prompt. Passing a `*-agent` label as the type fails with "Agent type not found." See the mapping table at the top of `references/agent-spawning.md`. For frontend-agent dispatch, REQUIRE the agent to invoke `frontend-design` and `ui-ux-pro-max` during their build (not just mention them — actually call the Skill tool).
10. **Spawn QE agent for testing** — this is mandatory, not optional (see below)
11. Coordinate and validate (wave gates between every parallel wave)
12. Gate on QA report
13. **Post-build verification** — in this order: (a) confirm the dev stack is actually listening (`curl -fsS http://localhost:<port>/` or `lsof -i :<port>` — a "validation pass" against a dead port is the most expensive way to declare success); (b) **reality gate** — exercise the real value path once and observe it land, *before* the pixel/source gates below (realistic mock data greens all of them). DoD item 4 is the canonical statement, including the "scaffold only" reporting rule; (c) invoke `render-sanity` for the four objective checks (visible-text smell scan, click-through every list, signed-out matrix, signed-in matrix) — a hard gate, the build is NOT done on FAIL; (d) invoke `ux-review` for the subjective pass (visual hierarchy, responsive, accessibility); (e) `code-review` and `security-review` as a second pass; (f) `deployment-checklist` if shipping. None of these are optional when the mission asks for them. **All UI validation — render-sanity, ux-review, Playwright passes — runs in a NON-HEADLESS Playwright browser; verifying design or function from headless screenshots, source reading, or curl is forbidden. Never let an agent report a UI verdict it inferred instead of observed.**
14. **Mission completion check** — re-read the original plan and tick every numbered step. For any step that wasn't done, write a one-line reason in `MISSION_SKILLS.md` or the build's final summary. The build isn't done until every numbered step is either ✅ done or has a written reason for being deferred.

For the full 14-phase playbook, read `references/phase-guide.md`. For mission-interpretation patterns and the skill-trigger heuristic table, read `references/mission-interpretation.md`.

## Runtime Detection

Read [the detailed guide](references/runtime-selection.md) before dispatch. Use parallel work only with permission and observed team capabilities. Otherwise use `references/sequential-execution.md`. For dynamic workflows, consult `references/workflow-orchestration.md`. Freeze contracts before implementation and verify each wave independently.

## File Ownership

Directory ownership takes precedence over pattern ownership. Subdirectory carve-outs are explicit. The canonical map lives in `references/file-ownership.md` — when in doubt, that overrides any individual role skill. If two roles would touch the same file, resolve the conflict by assigning that file to exactly one role before spawning. Unresolvable conflicts → human decision.

## Coordination Rules

- **Native parallel modes: never implement code yourself** — coordination only. Sequential mode permits only the approved BUILD_SLICE role packet.
- **All inter-agent communication goes through you**
- **Async, long-lived subagents where the build allows.** "Communication
  goes through you" governs *contract and shared-file changes* — it is not a mandate to block
  on every subagent reply. Prefer launching independent work and continuing, and long-lived
  subagents over one-shot spawns (in Workflow mode: `pipeline()` over a barrier wherever a
  stage doesn't need all prior results). Async changes *when you collect results*, not
  *whether the contract holds*.
- **Contract changes require the full protocol**: pause → update → version → notify → confirm
- **Shared file changes go through you** — relay to the owning agent
- **Circuit breaker at 3 failures** — see `references/circuit-breaker.md`. This *is* `loop-controller`'s no-progress/oscillation guardrail applied to agent dispatch (the same failures surviving 3 consecutive iterations → stop and escalate); every bounded-retry loop in the build shares that one stop-condition vocabulary — the Composition section's RUNS-AS-LOOPS bullet is the canonical loop-harness mapping.

## QE Agent Is Mandatory

Every native parallel orchestrated build **must** spawn a QE agent. Sequential builds instead require a separate session/reviewer or human QE against the same frozen criteria; missing independence blocks ACCEPTED, never silently waives verification. Testing is not optional. Even if the plan document does not mention testing, you are responsible for ensuring tests cover the built code. In native parallel mode, spawn QE after implementation agents complete (or in parallel if contracts are sufficient to write tests against); in sequential mode, deliver the frozen criteria and proof packet to the independent reviewer. A build without tests is an incomplete build — the Definition of Done cannot be satisfied without a passing QA gate.

## Validation Sequence

1. **Contract diff** — curl commands vs fetch calls, line by line
2. **Agent validation** — each agent runs their checklist
3. **Wave gate (CRITICAL)** — between every wave of parallel agents, run the integrated install + typecheck + test loop and route failures back **by file ownership** to the owning agent. Driving the wave red→green is an explicitly-dispatched `fix-until-green` loop: one root cause per iteration, the *same* gate command re-run after each fix, greens verified against the diff (see the green-gate anti-pattern below), stopped by the circuit breaker if the wave oscillates. **For any wave that touched UI, also run `design-token-guard`** (`--json`; non-zero `summary.errors` blocks the wave) **and its organization sibling `class-extraction-guard`** (`repeated-class-string` warns by default; set the rule to `error` — ideally scaffolded at bootstrap — to make it block) alongside typecheck; DoD item 12 is the canonical statement of why a UI build needs both. See `references/wave-gate.md` for per-stack commands and failure routing, and each guard skill's `references/wiring-into-orchestrator.md` for the gate snippet.
4. **QE agent testing** — the QE agent writes and runs tests, produces `qa-report.json`
5. **End-to-end testing** — you run this: startup, happy path, persistence, edge cases
6. **QA gate** — QE agent's `qa-report.json` must pass gate rules

## Workspace Bootstrap

For UI projects, the bootstrap wave invokes frontend-agent's consented `design-token-guard` project bundle before any UI authoring. Run its layout ERROR profile, class/CSS declaration organization checks and shared source-chrome checker at every UI wave and final DoD; any nonzero exit (including blocked inspection) routes by ownership. Preserve native teams/Agent/Workflow and mandatory independent QE; the local runner augments these, never replaces them. Do not overwrite hook managers or install globally. See the guard's `references/scaffolding.md` for preview/apply and explicit hook consent.

Any project with more than a single source file requires a root `README.md` and (for multi-service projects) a one-command `dev` script at the workspace root. The README's commands must actually run. See `references/workspace-bootstrap.md` for the required sections and the per-stack dev-aggregator table.

## QA Gate Rules

The QE agent outputs structured JSON per `skills/roles/qe-agent/references/qa-report-schema.json`. Before reading scores, **validate the report conforms to the schema** (all required top-level fields present, `scores` entries carry `score` + `notes`, `gate_decision` has `proceed` + `reason`); send a non-conformant report back to the QE agent for correction.

Build is blocked when:

- Status differs from PASS, any test failed or was skipped, or no test passed.
- `gate_decision.proceed = false`
- Any blocker with `severity: CRITICAL`
- `scores.contract_conformance.score < 3`
- `scores.security.score < 3`

**You do NOT override the QE gate.** Fix the issues and re-run as an explicitly-dispatched `fix-until-green` loop: each iteration fixes one real blocker and re-runs the QE agent against the *same* schema — never lower the thresholds or edit the report to pass. The loop informs; `gate_decision` decides — a no-progress escalation is a real blocker, not a number to paper over. Stop conditions: `gate_decision.proceed = true` or the circuit breaker (escalate to human).

## Context Management

When agents approach context limits, follow the handoff protocol in `references/handoff-protocol.md`. Spawn continuation agents with the handoff file as first message context.

## Anti-Patterns

Consult [the detailed guide](references/failure-modes.md) before dispatch and whenever a check fails. Inspect source before editing, keep verification independent and check the user-visible result. Never weaken a gate to make a report pass.

## Definition of Done

Before declaring completion, read [the detailed guide](references/completion-checklist.md) and verify every applicable item. Require evidence for the primary user journey, service integration, UI checks, documentation and clean startup. If a required check cannot run, report it as blocked.

## Supporting information

## Reference Documents

- **`references/mission-interpretation.md`** — how to read a multi-phase mission/plan as a script you EXECUTE, including the skill-trigger heuristic (when each composable skill earns its keep) and the `MISSION_SKILLS.md` template.
- **`references/workflow-orchestration.md`** — Workflow mode (ultracode / "workflow"): the phase→workflow map, role-agents-as-workflow-agents, implement + verify script skeletons with schemas, adversarial QA verification, and the caveats that bite. Read before authoring any Workflow script.
- **`references/phase-guide.md`** — the full 14-phase build playbook (Phase 0 external-services audit through Phase 14 post-build).
- **`references/team-sizing.md`** — how to size the agent team to the work; thresholds and starter formulas.
- **`references/file-ownership.md`** — canonical agent-to-directory ownership map and contract-first architecture overview.
- **`references/agent-spawning.md`** — the agent prompt template, the ~60-line split gate, the pre-dispatch checklist, AFK/HITL classification, spawn permissions, and a worked backend-agent example.
- **`references/wave-gate.md`** — per-stack install/typecheck/test commands and failure-routing protocol.
- **`references/workspace-bootstrap.md`** — required root README sections and the per-stack one-command `dev` aggregator table.
- **`references/port-conventions.md`** — the house port map, per-service bands, and the preflight/next-free allocation rule (with a `free_port` helper) that keeps a freshly-generated project from crashing on `EADDRINUSE` on its first `dev` run. Why `3000` is never an API port.
- **`references/circuit-breaker.md`** — the 3-failure circuit breaker for agent dispatch (= `loop-controller`'s no-progress guardrail). The loop-harness mapping — which build loops are configs of which loop skills — lives in the Composition section's RUNS-AS-LOOPS bullet.
- **`references/handoff-protocol.md`** — context-window handoff protocol for long-running builds.

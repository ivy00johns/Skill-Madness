# Selecting an execution mode

## Runtime Detection

```text
Is ultracode on (a system-reminder says so) OR did the user say "workflow"/"workflows"/"dynamic workflow"?
  YES → Workflow mode (PREFERRED): drive the implement + verify phases with the Workflow tool —
        deterministic JS that fans out the role-agents and adversarially verifies the result.
        Design/contracts stay inline. See "Dynamic Workflows" below + references/workflow-orchestration.md.
  NO → Is CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS set?
    YES → Native Agent Teams (tmux, TeammateTool, inbox, shared task list). Outer drive loop = orchestrator-task-loop: the lead loops the shared task list until every task is completed and passes its TaskCompleted gate, fed by the TeammateIdle hook.
    NO → Is the Agent/Task tool available?
      YES → Subagents via Task/Agent tool (parallel, no TeammateTool)
      NO → Sequential mode (work through roles one at a time after one plan approval; you coordinate, not the user)
```

Workflow mode is gated on those opt-in signals on purpose: the Workflow tool can spawn dozens of
agents, so absent ultracode or an explicit "workflow" ask, don't reach for it — the other runtimes
stay the default and behave exactly as before. Each agent role skill works standalone regardless of
runtime; only this orchestrator skill needs the full decision tree.

**Model defaults don't change this gate.** The dynamic-workflows *feature* ships enabled by
default on most plans, but *automatic* workflow orchestration happens only under `/effort
ultracode` (session-only; resets every new session). Which model the session runs is not an
opt-in signal — wait for the ultracode system-reminder or an explicit ask. The prompt trigger
keyword is `ultracode`; a natural-language "use a workflow" counts as the same opt-in.

**Model and effort are per-role dials, not only the ultracode gate.** Every dispatch takes
both a `model` and an `effort` — set them to the *work*, not one global level, per the tiering
policy in `model-adaptation` (the canonical home: task→tier map, priced ladder,
provider-relativity rule). Top tier at `xhigh`/`high` for load-bearing reasoning roles
(contracts, security, adversarial verification); mid tier for standard implementation;
mechanical/high-volume roles tier down to the cheapest model that clears the bar. Stay inside
ONE provider's ladder, and **pass `model` and `effort` explicitly on every spawn** — per-agent
defaults resolve to the session-start model, which goes stale after `/model`.

**Sequential mode**: When neither Agent Teams nor subagent spawning is available, or when single-agent sequential execution is selected, operate according to `references/sequential-execution.md`. Work through bounded role packets one at a time within a machine-checkable state transition graph (`DISCOVER → SCOPE_APPROVED → CONTRACTS_FROZEN → READY_QUEUE → BUILD_SLICE → WAVE_VERIFY → REVIEW_PACKET → INDEPENDENT_QE`). Apply each role skill's exact ownership boundaries and checklists. The owner approves the plan once at SCOPE_APPROVED; after that, drain the whole queue without per-slice or per-role prompts, parking blocked slices and batching questions to the end. Only a self-relaunching background or scheduled loop requires external wrapper constraints (timeouts, locks, budget caps). Independent verification is mandatory — same-context roleplay cannot self-certify release without disclosing unverified independence. Contracts and validation still apply — only the scheduling changes. That reference also says how to find role skills on a non-Claude host and what to do when a phase names a skill that host does not have.

## Dynamic Workflows (ultracode)

When Workflow mode is selected, the **execution substrate** changes but the contract-first
philosophy does not. You still spend 50% on design and contracts — and that work stays **inline,
in the main loop**, because it's the human-in-the-loop architecture phase. What moves onto the
Workflow tool is the parallel-implement and verify phases: instead of hand-spawning agents and
shepherding replies message by message, you author a Workflow script that launches them with real
control flow — fan-out, barriers, loop-until-green, adversarial verification.

A workflow `agent()` becomes one of your role-agents by invoking that role's skill from inside
the agent's prompt (or `agent({agentType})` when the role is a registered type). The brief is the
same distilled template from `references/agent-spawning.md`; contracts, file ownership, the wave
gate, and the QA gate rules all apply unchanged.

Work it **one workflow per phase, in sequence** — implement, then (after you run the wave gate
and read the reports) verify — so you stay at every gate. Keep HITL phases inline: a workflow
agent runs to completion once. The QA gate is still law — the verify workflow informs you, it
never overrides `gate_decision`.

**Read `references/workflow-orchestration.md` before authoring** — it has the phase→workflow map,
the implement/verify script skeletons (with schemas for structured agent reports and the QA gate),
the adversarial-verify pattern, and the caveats that bite (pure-literal `meta`, one-level nesting,
worktree isolation cost, budget scaling, no silent caps).

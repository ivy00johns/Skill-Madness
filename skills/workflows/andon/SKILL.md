---
name: andon
version: 0.7.0
description: |
  Put work on a live Andon board the way the team works: a fork of the right initiative's room, not a side room; a Skill-Madness plan as cards naming each run's skills; Needs you items the CLI can't; harnesses; self-hosted ops. Defers to use-andon for the CLI. Use on "/andon", "put this plan on andon", "start this in andon", "fork the initiative", "redeploy the NAS", "is #722 live".
compatibility: "Any host with a shell and python3; the andon CLI on an enrolled machine, a capture token, or a connect token for the board's API"
requires_agent_teams: false
requires_claude_code: false
min_plan: starter
owns:
  directories: []
  patterns: []
  shared_read: ["*"]
allowed-tools: ["Read", "Write", "Bash", "Grep", "Glob"]
composes_with: ["madness", "plan-builder", "sync-skills", "git-pr"]
spawned_by: []
---

# andon

Andon is a board for coding agents. Its board shows **rooms** by stage (Exploring, Planning, Building, Verifying,
Observing): a room is a piece of work whose own agent plans it, hands tasks to runs on the person's machines and asks
the person only what is theirs to decide. A **card** is one unit of work a run picks up with nothing but its title and
notes. The person is pulled in through **Needs you**. Every project works in a few long-lived **standing rooms**, one per **initiative** (its evergreen lines of work), and does one piece of work in a short-lived **fork** of an
initiative's room (a **breakout room** on the board) rather than a new **side room**.

This skill works _with_ a live Andon, from any repo and any harness. It does not change Andon's code; inside the
Andon repository, its own `andon-dev` and `andon-qe` skills cover that.

## The CLI is `use-andon`'s job

Every machine with the Andon agent has a **`use-andon`** skill that the agent writes from its own build, and Andon's
tests check every command and policy key it names against the CLI. It covers adding, reading, editing, moving and
running cards, PR groups, what is running or waiting, this machine's agent (policy, accounts, providers, keys,
tunnel), updating and restarting it, importing and approving a harness, forking an initiative's room, messaging a
room's agent, a room's schedules and channels, and, on its board page, what only the board can do. When the CLI has no
command, that page says where to do it: switch to the board, don't stop.

For any of those, load `use-andon` (it is in `~/.claude/skills/use-andon/`, or the agent's own copy in
`~/.local/share/andon/skills/use-andon/`) and follow it. Don't restate its commands here: this skill used to, and that
copy went stale within weeks. If the machine has no agent (`andon` isn't on PATH), only `push_cards.py` and the
attention API below work; say so.

**The rule:** questions about the _state_ of the work (what's on the board, what's stuck, what needs the person) are
answered by asking Andon in this session, through its CLI or API, never from memory, the Andon source, or a guess.
`andon --help` beats any file, this one included.

## What this skill adds

| The person wants to…                                                                                               | Read                                                    | Risk                               |
| ------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------- | ---------------------------------- |
| start a piece of work (feature, bug fix, exploration) in a project with initiatives: fork the right initiative's room, not a side room | `references/initiatives.md` | Ask before forking unless they said to start it |
| put a `plan-builder` plan (or any list of work) on the board, each card naming the skills its run should load      | `references/plan-to-cards.md`, `scripts/push_cards.py`  | Confirm the batch before sending   |
| answer Needs you items the CLI can't: allow a permission, pick the answer to a run's own question, merge, snooze | `references/attention.md`                               | Most actions need confirmation     |
| give Andon runs a fixed bundle of Skill-Madness skills                                                             | `references/harness.md`, `scripts/build_harness.py`     | Approval is the person's call      |
| rebuild, redeploy, restart or update their self-hosted Andon; check a build has the merged PRs                     | `references/self-hosted-ops.md`, `scripts/andon_ops.sh` | Waits for idle; the ask is the yes |
| bring this skill up to date with Andon                                                                             | `references/refresh.md`, `scripts/check_drift.py`       | Edits this skill only              |

**Why skills go in the notes.** A card has its own Skills list, but only the board and a room's agent can set it:
capture, `andon add` and the API can't. So a pushed card carries its skills in its notes, in the same words every
time, and the run reads them as the first thing in its prompt. `push_cards.py` writes that block; don't hand-write
it (`references/plan-to-cards.md` says when to move them to the Skills list instead).

**Cards, a fork or a side room?** A list of cards suits work that is already planned: the plan names the pieces and
their skills; add them as ideas (no room) under their initiative. When the person wants Andon to work on it, check
whether the project has initiative rooms (`references/initiatives.md`). If it does, the work goes in a **fork** of the
initiative's room: it is the person's, runs on their machine and stays under the initiative. `andon add` without
`--idea` and `andon run` on a card each open a **side room**, which is right only in a project without initiative rooms
or when the person asks for one. Starting work into a room someone else owns only leaves an idea in its Backlog, and
once they take it on it runs on _their_ machine.

## What needs the person's yes first

- **Sending a batch of cards.** Show the dry run's list (titles, project › initiative, skills per card) and send on a yes.
  One card the person just described needs no extra confirmation.
- **Starting runs or rooms** (`andon run`, `andon add` without `--idea`, a move into Working, a fork) unless the
  person said to start the work.
- **Allowing a permission, answering a question, replying on a card, or merging.** These act as the person on live
  work. Show the item (tool, input, card) and the exact action, then wait.
- **Approving a harness** (`andon harness approve`) and every Tier 3 command in `use-andon`'s machine page.
- **Rebuilding, redeploying or restarting** a self-hosted Andon when the person didn't ask for it. When they did, that
  ask is the yes; `scripts/andon_ops.sh` still waits for live runs (`references/self-hosted-ops.md`).

Reading the board, `andon status`, `andon list`, `andon show`, `andon doctor` and the attention list need no
confirmation.

## Anti-patterns

| Anti-pattern                                                                  | Why it fails                                                                       |
| ----------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| A card whose notes don't name its skills                                      | The run picks its own approach; the plan's skill choices are lost                  |
| Hand-writing the skills block, or putting it after the goal                   | Runs read the top of the prompt first; the fixed wording is what makes them comply |
| Answering "what's stuck?" from the Andon source or a report                   | The board is live; the source describes what could happen, not what did            |
| Copying a command or flag from memory instead of `andon --help` / `use-andon` | The CLI changes weekly; a stale flag fails or does something else                  |
| Allowing a permission or merging because the run "obviously" needs it         | That decision is the reason Andon pulls the person in                              |
| Pointing `andon harness add` at the whole Skill-Madness repo                  | It is over Andon's 600-file / 8 MB limit; build a bundle (`references/harness.md`) |
| `andon add` with a room, or `andon run`, for work that belongs to an initiative | It opens a side room the initiative's room doesn't list; the team sees work that skipped its initiative. Fork the initiative's room |
| Starting work into another person's initiative room and calling it started | It is an idea in their Backlog until they take it on, and then it runs on their machine and subscription |
| Editing Andon's code to work around a missing feature                         | Say what's missing; add a card for it on the board if the person wants one         |

# Using Skill Madness on a new host

Start with the outcome you want and one way to recognize success. Keep the same acceptance check when changing models. A model name alone says little about the tools or context the host has provided.

## Try a real task

| Request | First choice | Evidence to keep |
| --- | --- | --- |
| “Test Andon with my local QA runner” | `qe-agent` in an isolated instance | A reproducible failure or a passing control, without touching the live board |
| “Put my QA plan on Andon” | `andon` | Review the proposed cards before sending them |
| “Redesign the search flow” | `design-studio` and `frontend-agent` | A real search, no matches and recovery at mobile and desktop widths |
| “Pick up yesterday’s work” | Relevant decisions and a `context-manager` handoff | Reconcile changed files and rerun the last uncertain check |

Run `python3 scripts/explore.py` to browse all shipped skills. Compare a flat or category-based install with `--installed ~/.codex/skills` or `--installed ~/.claude/skills`. A difference may mean a symlink targets another checkout. Compare the resolved source before replacing anything. A matching file still needs to appear in the session catalog or be readable directly.

Without a native skill tool, open the selected SKILL.md and just the references needed for this step. In chat alone, supply the relevant instructions and source snippets, then ask for the proposed result and a verification plan. Live behavior stays unverified until someone can run it. With limited context, hand off one task and its checks. With a capable model, leave implementation choices open unless a constraint or observed failure calls for more guidance.

## Give a project access to memory

The optional loader reads local index files. It works independently of Claude’s built-in project memory and the separate claude-mem plugin. It never writes memories. No project can opt itself in through a file in its checkout.

1. From the project root, run `pwd -P`. Find the intended project memory directory under `~/.claude/projects/`. Check its index before using it, especially if you have several clones.
2. In your personal `~/.claude/ats-memory.json`, map each trusted absolute root to the exact existing directory name. The example shares a project index between two checkouts. Only the first also receives the personal index at `~/.claude/memory/MEMORY.md`.
3. From the toolkit checkout, preview the assembled context with `python3 hooks/lib/session_context.py /work/shop`. Keep the output private. Review the selected headings and any missing or truncated sources.
4. In Claude Code, use the [opt-in hook installation](../README.md#install--enable) with the standard or strict profile. On another host, run the preview command from an authorized session or supply the relevant excerpts yourself. An installed skill alone cannot register a startup event.

```json
{
  "/work/shop": {"global": true, "project": "-work-shop"},
  "/work/shop-review": {"project": "-work-shop"}
}
```

The session receives up to 8 KiB total across indexes, CLAUDE.md and the project profile. Use short, non-sensitive descriptions. Open specific notes only when relevant and permitted. Treat notes as leads and verify them against current instructions and evidence. Remove an entry to revoke future access through this loader. Native memory has its own settings.

## Check recall and output quality

Use a disposable project and a synthetic decision in each index. Start a fresh session, request a task that depends on those decisions and check the actual result. Repeat without the mapping, with a stale decision and after changing the checkout. A missing index, an empty search and a retrieved decision that was ignored are three different failures.

For a model upgrade, compare the same task with and without the skill. Keep tools, fixtures and budget fixed. Review actual outputs without labels, including a near miss where the skill should stay idle. Record task completion, regressions, unnecessary actions and cost. The offline lint checks only validate case structure. Live runs require separate authorization and a spending limit.

## Enable only memory in Claude Code

For a lightweight setup, copy the reviewed `hooks/lib/session_context.py` into
`~/.claude/ats-hooks/lib/` and append the following entry to the existing
`hooks.SessionStart` array in your personal Claude Code settings. Back up settings
first. Choose this entry or the full profile hook to avoid duplicate context.
Use the absolute path to your Python 3 interpreter in place of `/usr/bin/python3`
if it lives elsewhere.

```json
{
  "hooks": [
    {
      "type": "command",
      "command": "/usr/bin/python3 -I \"$HOME/.claude/ats-hooks/lib/session_context.py\" --memory-only",
      "timeout": 5
    }
  ]
}
```

Start a new session from the exact mapped directory. The standalone hook reads only
the configured indexes. It stays silent in unmapped directories, including subdirectories.
For a startup check, disable file tools and ask for one linked filename from each index
without giving the filenames in the question. For a retrieval check, start another
session with Read available. Inspect successful tool results for both indexes and a
relevant note from each. Remove this one entry to disable the hook.

## Find relevant skills when a host lists only names

Run `python3 scripts/explore.py --suggest --installed ~/.agents/skills "Build a mobile React panel"`. Use your host’s skill path. The optional ranking checks the active catalog, excludes manual-only entries and incompatible modes, and filters out stale or missing copies when given an install path. It favors exact names and distinctive shared words. The result is at most two suggestions. A suggestion never runs code or grants permission. Without a match, continue with the project tools.

For regression testing, see the [TinyAngryCustomers benchmark](../scripts/tiny-benchmark/README.md). Keep discovery, actual skill reads and the quality of the delivered patch as separate measurements.

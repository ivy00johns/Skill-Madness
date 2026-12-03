# Refresh this skill when Andon changes

Andon ships many changes a week. This skill records the commit it was last checked against
(`andon-pin.json`) and the files whose changes matter to it (`watched`). Refreshing means re-checking those, updating
what moved, and moving the pin. It edits only this skill's own files.

Run it when `andon --help` disagrees with a reference, when the person says Andon changed, or weekly. It can be
scheduled: `/loop 7d` or a `/schedule` routine that runs Step 1 and opens a PR only when it reports drift.

## Step 1: measure

```sh
python3 skills/workflows/andon/scripts/check_drift.py              # fetches ~/Work/andon; --andon-repo elsewhere
```

It prints the commits since the pin that touch the watched files, the CLI usage lines that changed in the source,
the installed agent's version against the pin, and any `andon <command>` this skill names that the installed help
lacks. Exit 0 means nothing moved, so stop. Exit 1 means there's drift to review.

## Step 2: read what moved

For each changed watched file, read the diff from the pin (`git -C ~/Work/andon diff <pin>..origin/main -- <file>`),
then the doc that explains it. Sort each change:

| Change                                               | Update                                                       |
| ---------------------------------------------------- | ------------------------------------------------------------ |
| A CLI command or flag (`cli.ts`, and `CARD_USAGE` in `andon-skill.ts`), or `use-andon` (`andon-skill.ts`, `andon-skill-references.ts`) | Usually nothing: `use-andon` owns the CLI and ships with the agent. Fix only the commands this skill names itself (`plan-to-cards.md`, SKILL.md), and what SKILL.md says `use-andon` covers |
| Capture fields or responses (`docs/reference/capture-api.md`, `apps/server/src/functions/http-fns.ts`) | `plan-to-cards.md`, `push_cards.py` |
| How notes reach the prompt (`template.ts`, recipes)  | `plan-to-cards.md` "How a card reaches the run"; recheck the skills block |
| Anything that gives a run skills (a new per-card skills design, capture fields, the run brief) | `plan-to-cards.md`, the skills block in `push_cards.py`, SKILL.md "Why skills go in the notes" |
| Attention / Needs you API, rooms (`instances/routes.ts`, `docs/guide/needs-you.md`, `docs/guide/rooms.md`) | `attention.md`, SKILL.md's opening paragraph |
| Harness format or limits                             | `harness.md`, `build_harness.py`                             |
| A new area the skill should know about               | Add the file to `watched` and a line to the routing table    |

Don't copy CLI detail back into this skill to cover a gap in `use-andon`. That gap is a change to Andon's
`andon-skill.ts`, where Andon's tests keep it true.

**Per-card skills exist, but capture can't set them.** A card has a Skills list the board and a room's agent fill,
and the run's brief turns it into a *Skills to use* block; Andon installs skills only through a project's harness.
The skills block in the notes stays because capture, `andon add` and `/api/v1` have no skills field. When a watched
change adds one (`docs/reference/capture-api.md`), tell the person before changing `push_cards.py`: sending the list
instead of the notes block changes what every pushed card does.

## Step 3: verify against the live system

Every changed claim needs proof from this session: `andon --help` output, a dry run of `push_cards.py`, a read
of the source, or one real capture on a card the person agrees to. Mark a claim you couldn't check "unverified" in
the file, not silently kept.

## Step 4: move the pin and ship

1. Set `commit` and `date` in `andon-pin.json` to the Andon commit you checked, and `installed_agent` to
   `andon version` on this machine.
2. Bump this skill's `version` (patch for wording, minor for a changed procedure or script).
3. Re-run `check_drift.py`; only (new) commands not yet installed should remain.
4. Lint (`scripts/lint-skills.sh`), then commit and open a PR with `git-pr`. List the Andon commits that drove each
   change in the PR body.

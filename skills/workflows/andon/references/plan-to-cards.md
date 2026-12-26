# Plan to cards: put work on the board with its skills

The job: take a plan (usually `plan-builder`'s, reached through `/madness`) and make one Andon card per buildable unit,
each card's notes telling the run which skills to load. Checked against the Andon commit in `andon-pin.json`.

## How a card reaches the run

- A card's **title and notes are in the run's brief**, the same for every kind of run; the recipe adds only its
  procedure. Captured notes pass through as instructions. A card made from a tracker issue has its notes fenced as untrusted
  data, so **never put the skills block on such a card**; capture a new card instead and link the issue with `url`.
- A card isn't a room. The board shows it in the stage matching its column (Backlog shows in Exploring), and a run
  works it once someone starts it. Capturing never starts a run.
- A card has its own **Skills** list (the card's Details on the board; a room's agent fills it for the tasks it hands
  off), and the run's brief turns it into a *Skills to use* block. Capture, `andon add` and `/api/v1` can't set that
  list, so this skill writes the same request into the notes. A person who wants Andon's own handling (a run held
  when no machine has a listed skill, Claude Code reminded of an unused one) moves the names to the card's Skills list
  on the board.
- A plain Claude Code run sees skills by name: the repository's `.claude/skills` and `~/.claude/skills` (symlinks
  from `/sync-skills` are fine). Codex sees `~/.agents/skills`. A run under a harness gets its own skills folder with
  only the harness's skills, so the block also says where to read each `SKILL.md`.

## Step 1: get the plan into cards

From a `plan-builder` plan, one card per **Key Feature** (or per component when features are small). Each
component and feature carries a `**Skills:**` line; when one doesn't, choose skills now (`skill-explorer`'s routing
table) and say which you chose. Set `repo` to the project repository's checkout when cards name skills that live in
its `.claude/skills`. Write `cards.json` beside the plan:

```json
{
  "team": "Web",
  "initiative": "Login revamp",
  "recipe": "code-change",
  "group": null,
  "plan": "docs/plans/login-revamp.md in the project's repo",
  "cards": [
    {
      "key": "contract",
      "title": "Define the session API contract",
      "goal": "An OpenAPI spec for /session that the backend and frontend cards build against.",
      "where": "api/openapi/; the plan's Shared Data Models section",
      "done": ["spec validates", "every endpoint has an example"],
      "skills": [{ "name": "contract-author", "why": "writes the spec from its templates" }, "git-pr"],
      "depends_on": []
    },
    {
      "key": "backend",
      "title": "Implement the session endpoints",
      "goal": "…",
      "done": ["contract-auditor passes", "tests green"],
      "skills": ["backend-agent", "fix-until-green", "contract-auditor", "git-pr"],
      "depends_on": ["contract"]
    }
  ]
}
```

The field names are the capture API's, which keep Andon's older words: **`team` is the project** (a repository on
the board), **`initiative`** is the initiative inside it (`andon add -p` and `andon list -p` take the same), and
**`project` is a goal**, the older planning level `andon projects` lists. Use `initiative`; `project` is ignored when
both are given.

| Field | Level | Meaning |
| --- | --- | --- |
| `team`, `initiative` | file, card | The project and the initiative inside it, by name (or id). An initiative alone brings its project. A name that matches nothing refuses the capture, and the `400` lists the names there are |
| `project` | file, card | A goal (the older level), as `andon projects` prints them. Only when the board has no initiative for the work |
| `recipe` | file, card | Recipe **slug**, as `andon recipes` lists them; `code-change` when left out. An unknown or archived slug refuses the capture |
| `template` | file, card | A card template's name; a name that matches nothing refuses the capture |
| `repo` | file | The project repository's local checkout; its `.claude/skills` count as installed for the name check |
| `group` | file | `null` for separate cards and PRs; `"new"` for one planned PR group holding every card, in order; or an open group's name |
| `skills` | card | Names, or `{name, why}`. Each must be installed on this machine (the script checks) |
| `goal`, `where`, `done`, `notes`, `url` | card | The rest of the notes, in that order after the skills block |
| `depends_on` | card | Keys of cards in this file. Sets capture order and writes a "Depends on" section |

**Pick skills per card, not per plan.** Name the skill that does the card's work (a role like `backend-agent`, a
loop like `fix-until-green`), what checks it (`contract-auditor`, `render-sanity`), and how it ships (`git-pr`). Three
or four is typical; a long list gets skimmed. Don't name `madness` on a card that already knows its work.

## Step 2: dry run, then confirm

```sh
python3 skills/workflows/andon/scripts/push_cards.py cards.json          # prints every card's notes and payload
```

It refuses unknown skill names, cycles, and unknown `depends_on` keys. Show the person a short list (title,
project › initiative, recipe, skills) and send on a yes.

## Step 3: send

```sh
python3 skills/workflows/andon/scripts/push_cards.py cards.json --send
```

- Cards go in dependency order, so a later card's "Depends on" names the earlier card's key (`WEB-12`).
- It stops at the first failed capture and writes `cards.receipt.json` (keys, ids, links). Running `--send` again
  resumes: cards the receipt records as landed are skipped, so a retry doesn't duplicate the board. `--again`
  ignores the receipt and captures everything.
- Auth: a **capture token** (`ANDON_CAPTURE_TOKEN`, the agent config's `captureToken`, or
  `~/.config/andon/capture.env`). The URL is the agent config's `apiUrl` + `/functions/v1/capture` unless
  `ANDON_CAPTURE_URL` is set. The person makes a token on the board (Settings → Connections → Capture tokens); never
  ask for it in the chat or print it.
- No token, but the agent is here: `andon add` captures as the person who enrolled the machine and needs none. Add
  each card with the notes the dry run printed (`andon add "<title>" -n "$(cat <notes file>)" -t <project> -p <initiative>
  -r <recipe> --idea --json`), in the dry run's order, putting each new key into the later cards' "Depends on".
- `400`: a project, initiative, recipe or template name matches nothing; the error says which and lists the real
  names. Fix `cards.json` and `--send` again to resume.
- `401`: the token is wrong or for another board (a token belongs to one board). `429`: over 30 a minute; wait a
  minute and `--send` again to resume.

## Step 4: check what landed

A name that matches nothing refuses its card, so what landed is filed where `cards.json` said. Read the receipt's
links (or `andon list -p <initiative> --json`) to show the person the keys.

## Step 5: start them

- Dependencies are written in the notes, not enforced. Start cards in order: the first, then each one whose
  dependencies are done. A `"group": "new"` push ships as one PR and runs its cards in order by itself.
- Start one with the card's **Run** button, or `andon run <KEY>` (`andon run "<group name>"` for a group). Nothing
  starts a card because it reached Ready. Ask before starting runs the person didn't ask to start.
- **In a project with initiative rooms** (`initiatives.md`), `andon run <KEY>` on a card with no room opens a side room
  for it. Fork the initiative's room instead and name the card keys in the fork's first message, so the work happens
  under the initiative, on the person's machine.

## When a room is the better fit

**Start work** on the board turns one sentence into a room whose agent plans the work, splits it into tasks, hands
them to runs and follows them through review and merge. Use it when the person wants Andon's own plan rather than
this one. The room's agent gives each task its own skills, from what the task's machine has and the repository's own;
tell it which Skill-Madness skills to prefer if they matter. In a project with initiative rooms, that room is a fork
of the initiative's room (`initiatives.md`); elsewhere, `andon add` without `--idea` opens a room for the card.

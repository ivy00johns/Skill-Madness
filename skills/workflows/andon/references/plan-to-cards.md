# Plan to cards: put work on the board with its skills

The job: take a plan (usually `plan-builder`'s, reached through `/madness`) and make one Andon card per buildable unit,
each card's notes telling the run which skills to load. Checked against the Andon commit in `andon-pin.json`.

## How a card reaches the run

- A card's **title and notes are the run's prompt**, rendered into the recipe's template (`{{title}}`, `{{notes}}`).
  Captured notes pass through as instructions. A card made from a tracker issue has its notes fenced as untrusted
  data, so **never put the skills block on such a card**; capture a new card instead and link the issue with `url`.
- A card isn't a room. The board shows it in the stage matching its column (Backlog shows in Exploring), and a run
  works it once someone starts it. Capturing never starts a run.
- Andon has no per-card skills (andon PR #499 removed the skills shelf). The notes are the only way to tell a run
  which skills to use.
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
  "project": "Login revamp",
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
the board) and **`project` is a goal inside it** (what `andon projects` lists; every project has a General one).

| Field | Level | Meaning |
| --- | --- | --- |
| `team`, `project` | file, card | The project and the goal inside it, by exact name (or id) as `andon teams` / `andon projects` print them. A goal alone brings its project |
| `recipe` | file, card | Recipe **slug**: `code-change` (the default when left out), `bug`, `app-new`, `generic` |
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
project › goal, recipe, skills) and send on a yes.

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
  `ANDON_CAPTURE_URL` is set. The person makes a token on the board (Settings → Connections → Developer → Capture
  tokens); never ask for it in the chat or print it.
- No token, but the agent is here: `andon add` captures as the person who enrolled the machine and needs none. Add
  each card with the notes the dry run printed (`andon add "<title>" -n "$(cat <notes file>)" -t <project> -p <goal>
  -r <recipe> --json`), in the dry run's order, putting each new key into the later cards' "Depends on".
- `401`: the token is wrong or for another board (a token belongs to one board). `429`: over 30 a minute; wait a
  minute and `--send` again to resume.

## Step 4: check what landed

A project or goal name that matches nothing still files the card, without an error. After sending, run
`andon list --json` (or open each link) and confirm each card's project › goal and recipe.

## Step 5: start them

- Dependencies are written in the notes, not enforced. Start cards in order: the first, then each one whose
  dependencies are done. A `"group": "new"` push ships as one PR and runs its cards in order by itself.
- Start one with the card's **Run** button, or `andon run <KEY>` (`andon run "<group name>"` for a group). Nothing
  starts a card because it reached Ready. Ask before starting runs the person didn't ask to start.

## When a room is the better fit

**Start work** on the board turns one sentence into a room whose agent plans the work, splits it into tasks, hands
them to runs and follows them through review and merge. Use it when the person wants Andon's own plan rather than
this one; its tasks carry no skills block unless the person tells the room's agent which skills to use. Nothing here
can start a room.

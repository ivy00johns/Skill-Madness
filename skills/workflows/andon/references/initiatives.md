# Initiatives: where new work goes

Checked against the Andon commit in `andon-pin.json` (`docs/guide/initiatives.md`, `docs/guide/standing-rooms.md`,
`docs/internal/specs/forked-rooms.md`).

A project can work in **standing rooms**: one long-lived room per **initiative** (its evergreen lines of work, such as
Rooms, Machines or Settings), plus each person's own room, **Yours**. In such a project the team expects work to happen
in an initiative's room or in a **fork** of it, not in a new **side room** per piece of work. A side room is what
`andon add` opens. A day of side rooms looks to the team like work that skipped its initiative, and they notice.

## Who owns what, and whose machine runs it

The initiative's room belongs to its owner, often one person for every initiative in the project. Its agent runs on
_their_ machine and _their_ subscription. That decides what each path does:

| Path                                                  | Who owns the work  | Where it runs                                                                                                                                                                                              |
| ----------------------------------------------------- | ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Fork** the initiative's room                        | The person forking | Their own machine, agent and model, picked when forking. The initiative's people see it in the room's Forks list and can post in it; merging back sends a summary and ideas into the initiative's **Next** |
| **Start work** into a room the person owns (or Yours) | The person         | That room's machine. The words become a topic and a message to its agent                                                                                                                                   |
| **Start work** into _someone else's_ initiative room  | The room's owner   | Nothing runs yet. The words become an idea in that room's **Next**, with the person's name on it. When the owner takes it on, it runs in their room, on their machine                                      |
| `andon add -t <project> -p <initiative>`              | The person         | Their machine, in a new **side room**. The card is filed under the initiative but isn't a fork, and the initiative's room doesn't list it                                                                  |
| `andon add --idea -p <initiative>` (or capture)       | The person         | Nothing runs. A card in the Backlog, filed under the initiative, with no room                                                                                                                              |

So for a person who doesn't own the initiative rooms, **fork**. It is the only path that is theirs, runs on their
machine and still sits under the initiative. Starting work into the owner's room hands the work, and its compute, to
the owner, and nothing happens until they act.

## Tell whether a project works this way

1. `andon projects -t <project>` lists its initiatives (the names `-p` takes).
2. `andon rooms --json` lists the open rooms. When a room's `title` is an initiative's name, that is the initiative's
   room; its `key` is what to open. The CLI doesn't yet say a room's kind (initiative, Yours, fork or side room), so
   match by title and say so if it's ambiguous.
   Each room has an `owner_id`. Compare it with the person's own room (the open room titled `Yours`): the same id
   means they own that initiative room and can start work in it; a different one means it is someone else's, so fork.
   A room whose title matches no initiative `andon projects` lists isn't an initiative's room (a side room, or an
   archived initiative's): don't fork it.
3. When the project has initiative rooms, route work as below. When it has none (Standing rooms off), `andon add`
   with a room is the normal path.

## Route a piece of work

1. **Pick the initiative it serves.** Use the one the person named. Otherwise match the work to an initiative's name
   and description, and say which you picked. Bug fixes go to the initiative whose area they're in, not a side room.
   When two fit, or none clearly does, ask.
2. **Fork that initiative's room**, with a one-line purpose (at most 200 characters) that says what the fork is for.
   Ask before forking unless the person said to start the work: a fork spends runs on their machine.
3. **Give the fork the work.** The fork's agent starts with the initiative's name, its room's key, its playbook and the
   purpose. Post the details (the plan, the card keys, the bug's repro) as the first message in the fork's chat.
4. **When it's done**, the fork merges back (**Merge back** in the fork; its owner checks the summary and ideas in the
   sheet, then **Merge and close**) or closes. Forks are short-lived; an open one goes quiet after a week and Andon asks
   its owner to merge or close it.

Use a side room (`andon add` with a room) only when no initiative fits and the person agrees, or when they ask for one.
A planned batch of cards with their skills is still fine as `--idea` cards filed under the initiative
(`plan-to-cards.md`); then fork the initiative to work them, and name the card keys in the fork's first message,
instead of `andon run`-ing each card into its own side room.

## How to fork

**From the CLI**: not yet. `andon fork` is proposed on the hosted board (AND-1028). When `andon --help` lists it,
use it and stop driving the board for this.

**On the board**, until then, in the browser the person's session is signed in to (the host's browser tool; where
the person's rules name one, such as Playwright, use that):

1. Open the initiative's room: `<board>/o/<org>/card/<room KEY>`, or the project's rooms page and its tab.
2. Press **Fork** in the room's **Forks** section (between In flight and Next; on a phone, in the room's Overview), or
   choose **Fork…** from the room's **⋯** menu. **Fork** shows only to people who can take part in the room.
3. Type the purpose. Pick the machine, agent and model: the person's own machine with the project's repository, and
   the agent and model they use for this work.
4. Press **Fork**. The fork opens; post the work in its message box.

When Andon refuses (12 forks open on the initiative, 3 of the person's own open in it, the room closed, the machine
can't run a room), the sheet says why. Report those words; don't work around a limit with a side room without asking.

## What not to do

- Don't `andon add` a card with a room for work that belongs to an initiative. It opens a side room.
- Don't **Start work** into someone else's initiative room and report the work as started. It is an idea waiting on
  them, and it will run on their machine.
- Don't fork a fork or a side room. Andon refuses; fork the initiative's room.
- Don't post into the initiative's own chat to get work done there unless the person owns that room.

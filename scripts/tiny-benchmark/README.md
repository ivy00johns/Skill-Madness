# TinyAngryCustomers regression benchmark

Use a trusted local Port Grumble checkout with installed dependencies, Chromium for Playwright and the original eight synthetic recordings in `.grumble`. The fixture IDs and 65 checks are in [cases.cjs](cases.cjs) and [score.cjs](score.cjs). Private recordings, credentials, traces and generated code stay out of Git. The models see six recordings. The evaluator holds back another comparison pair and controlled mutations. This suite targets that specific snapshot.

## Run a comparison

Use Python 3.9+ with PyYAML, Node 22 and authenticated model CLIs. Run from the Skill Madness root. Grading the original is free of model calls and exercises the build, dependencies and fixtures. Each live command consumes model usage. Claude takes a per-session USD estimate ceiling. Codex uses the logged-in account without a dollar cap.

```sh
app="$HOME/Projects/TinyAngryCustomers"
suite=scripts/tiny-benchmark
python3 "$suite/grade.py" "$app" original
python3 "$suite/run.py" "$app" sonnet without --cap 3
python3 "$suite/run.py" "$app" sonnet with --cap 3
python3 "$suite/run.py" "$app" sonnet ranked --cap 3
python3 "$suite/grade.py" "$app"
python3 "$suite/evidence.py"
```

Repeat with `opus`, `gpt-6.3-astra` and `gpt-6.2-sol`. Use a fresh `--repeat N` each round and alternate the order of the arms. Compare only sessions with equivalent permissions. Codex defaults to workspace write. Local sockets or Chromium may be unavailable there. The optional `--full-local` runs Codex outside the sandbox. Use only on a trusted isolated machine. Claude can run arbitrary shell commands, including when grading generated code. No external MCP servers are needed. The model providers still receive the task and the files their tools read.

The runner copies the app into `.workspaces/tiny-live`. It uses a temporary authentication link for Codex, native project skill directories and synthetic memory indexes. Claude loads both indexes through SessionStart. Codex receives the same loader output through project instructions. Fresh randomized receipts are present only in linked notes. The task requests recall explicitly. This measures access under instruction, leaving spontaneous recall and long-term retention untested.

- **without** keeps built-in tools and memory but omits the Skill Madness catalog.
- **with** exposes the catalog for native discovery. No skill is named in the task.
- **ranked** adds up to two automatically selected names and descriptions to startup context. The model decides whether to read them.

## Evaluate the result

Each grade copies only the two submitted files into a fresh app. Review `grade/result.json` and `grade/screens` under each trial. Typecheck, production build, existing tests, 32 verifier checks and 33 browser panel checks are independent gates. Type errors can survive transpilation. Treat an incomplete gate or failed CLI as unverified. A correct original grade reproduces 16/32 and 14/33.

Inspect the 320px and 480px captures without model labels. Compare action position, total height, repeated details and the visibility of the decision. Text pattern checks are approximate. Review surprising misses against the rendered copy. The cancelled case deliberately retains a prior successful result. Report a missing end time separately from an invalid terminal status.

The evidence script distinguishes a catalog entry from a successful Skill call or a file read with matching frontmatter. Compare receipt values in tool output with those returned in the final answer. The script cannot prove that a model followed every instruction it read. Keep raw traces private.

## Test harder work with passive indexes

The `--hard` and `--assessment` variants supply index titles and links at startup. Neither task asks for recall. The global note gives a random test-title tag. The project note gives a random test filename. Neither value appears in the task or the startup index. Score a read only when the value occurs in tool output and score use only from the submitted filename or a test title in the runner output. A fresh session can read a note without applying it. This tests prompted work with passive index availability, not long-term retention.

The `brief` arm runs the local ranker over the request, checks the installed files against the shipped versions and hands off an invocation or direct-read instruction with any short evidence checklist. Models remain free to skip irrelevant matches. The `without` arm has identical indexes and no toolkit. Both code-only variants omit existing browser test launchers from the trial copy. Compilation and grading are performed separately on clean copies. Full local shell access can still run arbitrary commands.

```sh
app="$HOME/Projects/TinyAngryCustomers"
suite=scripts/tiny-benchmark
python3 "$suite/run.py" "$app" opus without --hard --cap 3
python3 "$suite/run.py" "$app" opus brief --hard --cap 3
python3 "$suite/grade_history.py" "$app"
python3 "$suite/run.py" "$app" sonnet without --assessment --cap 3
python3 "$suite/run.py" "$app" sonnet brief --assessment --cap 3
python3 "$suite/grade_assessment.py" "$app"
python3 "$suite/grade_assessment.py" "$app" --stress
```

Each grade writes a fresh directory inside its trial in `.workspaces/hard` or `.workspaces/assessment`. Pass a new `--version` when regrading the same answer. Check `summary.json`, the test logs and the clean controls. Review errors separately from missed faults.

- History reconciliation exercises 65 proof cases and 40 matching cases, including an independent exhaustive matching oracle and a dense history. A separate adapter introduces twelve regressions into the public functions. Look for both lost-failure and lost-pass detection. An assertion failure or an explicit frozen-array guard catches a fault. Adapter errors invalidate the measurement.
- Assessment tests run against the unchanged verdict engine and then one fault at a time. Keep the 24 initial faults separate from the 16 stress faults. The second panel tests combinations such as a missing card and otherwise sufficient search evidence. It was added after the first panel exhibited a ceiling effect. The grader checks each source anchor before modifying a disposable copy.
- Compare implementation checks, regression detection, skill access and recall separately. Never count an adapter crash as a successful test. A comparison with the brief changes both delivery and guidance. It cannot establish the effect of invocation alone.

## Use the handoff outside the benchmark

Preview with `python3 scripts/explore.py --brief --installed ~/.claude/skills "Debug verification that accepts incomplete evidence"`. The helper only reads matching files. On Claude Code, the optional [prompt adapter](../skill-brief.py) takes a UserPromptSubmit JSON event on stdin and the trusted install path via `--installed`. Register it as a command using absolute paths in your own hook configuration if desired. It emits additional context only for matching prompts and does not modify settings or run the selected skill. A mismatched install needs a separately authorized update. Other hosts can insert the preview text in their own task context.

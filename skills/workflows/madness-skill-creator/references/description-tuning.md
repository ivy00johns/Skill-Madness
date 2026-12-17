# Improving trigger accuracy

## Description Optimization

The description field in SKILL.md frontmatter is the primary mechanism that determines whether Hermes invokes a skill. After creating or improving a skill, offer to optimize the description for better triggering accuracy.

### Step 1: Generate trigger eval queries

Create 20 eval queries — a mix of should-trigger and should-not-trigger. Save as JSON:

```json
[
  {"query": "a real user task", "should_trigger": true, "provenance": "real"},
  {"query": "a generated near-miss", "should_trigger": false, "provenance": "synthetic"}
]
```

The queries must be realistic and something a Hermes user would actually type. Not abstract requests, but requests that are concrete and specific and have a good amount of detail. For instance, file paths, personal context about the user's job or situation, column names and values, company names, URLs. A little bit of backstory. Some might be in lowercase or contain abbreviations or typos or casual speech. Use a mix of different lengths, and focus on edge cases rather than making them clear-cut (the user will get a chance to sign off on them).

Bad: `"Format this data"`, `"Extract text from PDF"`, `"Create a chart"`

Good: `"ok so my boss just sent me this xlsx file (its in my downloads, called something like 'Q4 sales final FINAL v2.xlsx') and she wants me to add a column that shows the profit margin as a percentage. The revenue is in column C and costs are in column D i think"`

For the **should-trigger** queries (8-10), think about coverage. You want different phrasings of the same intent — some formal, some casual. Include cases where the user doesn't explicitly name the skill or file type but clearly needs it. Throw in some uncommon use cases and cases where this skill competes with another but should win.

For the **should-not-trigger** queries (8-10), the most valuable ones are the near-misses — queries that share keywords or concepts with the skill but actually need something different. Think adjacent domains, ambiguous phrasing where a naive keyword match would trigger but shouldn't, and cases where the query touches on something the skill does but in a context where another tool is more appropriate.

The key thing to avoid: don't make should-not-trigger queries obviously irrelevant. "Write a fibonacci function" as a negative test for a PDF skill is too easy — it doesn't test anything. The negative cases should be genuinely tricky.

### Step 2: Review with user

Present the eval set to the user for review using the HTML template:

1. Read the template from `assets/eval_review.html`
2. Replace the placeholders:
   - `__EVAL_DATA_PLACEHOLDER__` -> the JSON array of eval items (no quotes around it — it's a JS variable assignment)
   - `__SKILL_NAME_PLACEHOLDER__` -> the skill's name
   - `__SKILL_DESCRIPTION_PLACEHOLDER__` -> the skill's current description
3. Write to a temp file (e.g., `/tmp/eval_review_<skill-name>.html`) and open it: `open /tmp/eval_review_<skill-name>.html`
4. The user can edit queries, toggle should-trigger, add/remove entries, then click "Export Eval Set"
5. The file downloads to `~/Downloads/eval_set.json` — check the Downloads folder for the most recent version in case there are multiple (e.g., `eval_set (1).json`)

This step matters — bad eval queries lead to bad descriptions.

### Step 3: Run the optimization loop

Tell the user: "This will take some time — I'll run the optimization loop in the background and check on it periodically."

Save the eval set to the workspace, then run in the background:

```bash
python -m scripts.run_loop \
  --eval-set <path-to-trigger-eval.json> \
  --skill-path <path-to-skill> \
  --model <current-model-id> \
  --max-iterations 5 \
  --verbose
```

Choose the owner-approved endpoint catalog ID for the worker (`--worker-model`) and optimizer (`--model`); never infer account availability from the assistant's identity. Keep a stable `--holdout-state-dir` under `.workspaces/<skill>/` across runs. Explicit cross-provider optimizer/worker choices require provider/privacy/budget approval first.

While it runs, periodically tail the output to give the user updates on which iteration it's on and what the scores look like.

This handles the full optimization loop automatically with strict SO-4 split hygiene:

1. Deterministic per-item hashing partitions the eval queries into train, dev (validation), and held-out test sets without split drift.
2. The loop evaluates the candidate description (running queries across workers with isolated HOME and pinned model), then calls the model to propose improvements based on train failures.
3. Candidate selection is based strictly on train/dev sets during iteration — the held-out test set is NEVER used to pick the winner.
4. When optimization completes, real held-out items are atomically consumed before the final check, even if it errors. Persistent query claims and frozen splits prevent reuse or changing ratios/provenance across restarts. Synthetic/missing-provenance items train only. Empty splits block rather than move test items. JSON returns separate selection and final-test scores; `--results-dir` saves JSON and local HTML (no automatic browser launch). Small deltas require repeated trials, not a single lucky score.
5. `scripts/check_matrix.py` validates frozen F3/F5 receipt records; it never dispatches models. Offline fixture/load success is not live-host efficacy. See `docs/standards/cross-host-matrix-spec.md` in the checkout for the bounded matrix protocol.

### Choosing the host

`--host hermes` (default) drives Hermes Agent. `--host freebuff` runs Freebuff's real root agent and skill engine through the Codebuff SDK against an OpenAI-compatible endpoint you choose (FreeLLMAPI for $0, or OpenRouter for Freebuff's hosted model) — the `freebuff` CLI itself cannot be scripted. It needs a Codebuff source checkout and `bun`, and a candidate marked `disable-model-invocation: true` cannot be scored because Freebuff never lets the model load it. Read `references/freebuff-host.md` before the first Freebuff run.

### How skill triggering works in Hermes

Understanding the triggering mechanism helps design better eval queries. Skills appear in Hermes' available_skills list with their name + description, and the agent decides whether to consult a skill based on that description. The important thing to know is that the agent only consults skills for tasks it can't easily handle on its own — simple, one-step queries like "read this PDF" may not trigger a skill even if the description matches perfectly, because the agent can handle them directly with basic tools. Complex, multi-step, or specialized queries reliably trigger skills when the description matches.

This means your eval queries should be substantive enough that the agent would actually benefit from consulting a skill. Simple queries like "read file X" are poor test cases — they won't trigger skills regardless of description quality.

### Step 4: Apply the result

Take `best_description` from the JSON output and update the skill's SKILL.md frontmatter. Show the user before/after and report the scores.

---

#!/usr/bin/env bats

setup() {
  cd "$BATS_TEST_DIRNAME/../.."
}

@test "catalog includes every shipped skill and compares files without installing them" {
  mkdir -p "$BATS_TEST_TMPDIR/madness" "$BATS_TEST_TMPDIR/orchestrator"
  cp skills/meta/madness/SKILL.md "$BATS_TEST_TMPDIR/madness/"
  mkdir -p "$BATS_TEST_TMPDIR/workflows/andon"
  cp skills/workflows/andon/SKILL.md "$BATS_TEST_TMPDIR/workflows/andon/"
  printf 'older' > "$BATS_TEST_TMPDIR/orchestrator/SKILL.md"
  python3 scripts/explore.py --installed "$BATS_TEST_TMPDIR" --json > "$BATS_TEST_TMPDIR/list.json"
  python3 - "$BATS_TEST_TMPDIR/list.json" <<'PY'
import json, sys
rows = json.load(open(sys.argv[1]))
names = {row["name"]: row for row in rows}
assert len(names) == len(json.load(open(".claude-plugin/plugin.json"))["skills"])
assert names["andon"]["installed"] == "match"
assert names["madness"]["installed"] == "match"
assert names["orchestrator"]["installed"] == "different"
assert names["ui-brief"]["installed"] == "missing"
assert all("archive/" not in row["source"] for row in rows)
PY
}

@test "unknown hosts adapt to observed tools and retain refusal conditions" {
  python3 - <<'PY'
import sys
sys.path.insert(0, "scripts")
from explore import catalog
def choose(name, caps, *conditions):
    return next(r for r in catalog(name, "future-host", set(caps), set(conditions), None) if r["name"] == name)
basic = ["read_files", "write_files", "run_shell"]
parallel = basic + ["spawn_subagent", "parallel_subagents"]
assert choose("orchestrator", basic)["mode"] == "sequential"
assert choose("orchestrator", basic + ["spawn_subagent"])["mode"] == "sequential"
assert choose("orchestrator", parallel)["mode"] == "native-parallel"
assert choose("orchestrator", parallel, "unattended_without_budget_enforcement")["status"] == "REFUSED"
assert choose("orchestrator", [])["status"] == "SKIPPED"
assert choose("render-sanity", basic)["mode"] == "source-only"
assert choose("render-sanity", ["browser_automation"])["mode"] == "live"
assert choose("context-manager", [])["quality"] == "unverified"
PY
}

@test "field guide embeds the filtered catalog as data" {
  python3 scripts/explore.py design-studio --html > "$BATS_TEST_TMPDIR/guide.html"
  python3 - "$BATS_TEST_TMPDIR/guide.html" <<'PY'
import json, sys
text = open(sys.argv[1]).read()
payload = text.split('id="catalog">')[1].split("</script>")[0]
assert "<" not in payload
rows = json.loads(payload)
assert any(r["name"] == "design-studio" for r in rows)
assert all("design-studio" in (r["name"] + r["description"]).lower() for r in rows)
PY
}

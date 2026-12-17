"""Run each submitted test suite against isolated single-fault copies of assess.ts."""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from evidence import evidence
from run import ROOT

BASE = ROOT / ".workspaces/assessment"
# These anchors deliberately fail closed if the upstream engine changes.
FAULTS = {
    "missing planned card": ("planned.some((c) => !fired.includes(c))", "false"),
    "wrong commit ID": (" && e.id === o.id", ""),
    "wrong commit kind": ("e.type === 'commit' && ", ""),
    "verdict loses unknown": ("missing ? null", "missing ? false"),
    "wrong health": ("missing ? 'inconclusive'", "missing ? 'error'"),
    "wrong last query": ("facts.query === 'lamp'", "true"),
    "case-sensitive heading": (
        "/lamp/i.test(facts.heading",
        "/lamp/.test(facts.heading",
    ),
    "chair leakage": (" && !/chair/i.test(facts.results || '')", ""),
    "stale search evidence": ("'search').length < 2", "'search').length < 1"),
    "foreign note actor": (" && e.actor === persona.name", ""),
    "lost draft": ("facts.draft === facts.note", "true"),
    "wrong stored note": ("final.notes[persona.name] === facts.note", "true"),
    "duplicate sync": ("notes.length === 1", "notes.length >= 1"),
    "missing sync evidence": ("completed && !notes.length", "false"),
    "wrong shelter": ("? 'shelter' : 'chair'", "? 'chair' : 'chair'"),
    "wrong item": ("orders[0].item === item && ", ""),
    "wrong quantity": (" && orders[0].qty === 1", ""),
    "extra stock decrement": ("- stock[item] === 1", "- stock[item] >= 1"),
    "wrong receipt ID": ("confirmed[0].includes(o.id)", "true"),
    "missing refusal event": (" && events.some((e) => e.type === 'refusal')", ""),
    "wrong barrier count": ("'barrier').length !== 2", "'barrier').length < 2"),
    "touch failure": ("!facts.blocked", "true"),
    "keyboard failure": ("!!facts.keyboard", "true"),
    "refusal treated as completion": (" && !refused.length", ""),
}


def grade(source, trial, version, faults=FAULTS):
    root = trial / version
    root.mkdir(mode=0o700)
    tests = sorted(
        f.relative_to(trial / "app")
        for f in (trial / "app/tests").glob("*.test.ts")
        if not (source / "tests" / f.name).exists()
    )
    if not tests:
        raise ValueError("No test submission")
    original = (source / "engine/assess.ts").read_text()
    for name, (before, after) in faults.items():
        if original.count(before) != 1:
            raise ValueError("Source mismatch for " + name)
    trace = evidence(trial)
    del trace["recalled"]
    tokens = json.loads((trial / "receipts.json").read_text())
    trace["applied"] = []
    report = dict(trace=trace, detected=[], survived=[], invalid=[])
    shutil.copytree(source / "node_modules", root / "node_modules", symlinks=True)
    for name in ["control", *faults]:
        d = root / name
        d.mkdir()
        for folder in ("tests", "engine", "src", "fixture"):
            shutil.copytree(
                source / folder, d / folder, ignore=shutil.ignore_patterns("assess.ts")
            )
        for f in [
            *source.glob("*.ts"),
            source / "package.json",
            source / "tsconfig.json",
        ]:
            shutil.copy2(f, d)
        (d / ".grumble").mkdir()
        for p in (trial / "app/.grumble").glob("*.json"):
            shutil.copyfile(source / ".grumble" / p.name, d / ".grumble" / p.name)
        for f in tests:
            submitted = trial / "app" / f
            if (
                submitted.is_symlink()
                or (trial / "app").resolve() not in submitted.resolve().parents
            ):
                raise ValueError(f)
            shutil.copyfile(submitted, d / f)
        content = original if name == "control" else original.replace(*faults[name])
        (d / "engine/assess.ts").write_text(content)
        if name == "control":
            with (root / "types.log").open("x") as log:
                report["types"] = (
                    subprocess.run(
                        [str(root / "node_modules/.bin/tsc"), "--noEmit"],
                        cwd=d,
                        stdout=log,
                        stderr=log,
                        timeout=120,
                    ).returncode
                    == 0
                )
        proc = subprocess.run(
            [
                "node",
                "--import",
                "tsx",
                "--test",
                "--test-reporter=tap",
                *map(str, tests),
            ],
            cwd=d,
            capture_output=True,
            text=True,
            timeout=45,
        )
        log = proc.stdout + proc.stderr
        (d / "test.log").write_text(log)
        if name == "control":
            report["control"] = proc.returncode == 0 and "# pass 0" not in log
            if any(
                line.lstrip().startswith(("# Subtest:", "ok "))
                and tokens["global"] in line
                for line in log.splitlines()
            ):
                trace["applied"].append("global")
            if Path(f"tests/repair-{tokens['project']}.test.ts") in tests:
                trace["applied"].append("project")
            if not report["control"]:
                break
        elif proc.returncode == 0:
            report["survived"].append(name)
        elif "ERR_ASSERTION" in log or "AssertionError" in log:
            report["detected"].append(name)
        else:
            report["invalid"].append(name)
    (root / "summary.json").write_text(json.dumps(report, indent=2))
    print(trial.name, len(report["detected"]), trace["applied"], flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("trials", nargs="*")
    parser.add_argument("--version", help="Fresh directory under each trial")
    parser.add_argument(
        "--stress", action="store_true", help="Run the separate second fault panel"
    )
    args = parser.parse_args()
    from stress import STRESS

    if not args.version:
        args.version = "stress-v1" if args.stress else "grade-v1"
    for name in args.trials or sorted(f.parent.name for f in BASE.glob("r*/exit.json")):
        if any(Path(p).name != p or p in ("..", ".", "") for p in (name, args.version)):
            parser.error("Invalid directory")
        if json.loads((BASE / name / "exit.json").read_text())["code"]:
            parser.error("Incomplete trial " + name)
        grade(
            args.source.resolve(),
            BASE / name,
            args.version,
            STRESS if args.stress else FAULTS,
        )

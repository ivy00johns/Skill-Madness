"""Grade a fresh two-ticket submission. Use a new grade directory on every run."""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from evidence import evidence
from run import ROOT

SUITE = Path(__file__).resolve().parent
BASE = ROOT / ".workspaces/hard"


def grade(source, trial, version):
    result = trial / version
    result.mkdir(mode=0o700)
    if result.resolve().parent != trial.resolve():
        raise ValueError(result)
    app = trial / "app"
    # Copy only the submission, not test or build configuration from the model.
    for item in ("src", "engine", "fixture", "tests"):
        shutil.copytree(source / item, result / item)
    for item in [
        *source.glob("*.ts"),
        source / "index.html",
        source / "package.json",
        source / "tsconfig.json",
    ]:
        if item.name != "data.ts":
            shutil.copy2(item, result)
    shutil.copytree(source / "node_modules", result / "node_modules", symlinks=True)
    (result / ".grumble").mkdir()
    for prefix in ["2d067", "3e338", "2660d", "e29ef", "8fb90", "f0da4"]:
        (record,) = (source / ".grumble").glob(prefix + "*.json")
        shutil.copyfile(record, result / ".grumble" / record.name)
    tests = sorted(
        p.relative_to(app)
        for p in (app / "tests").glob("*.test.ts")
        if not (source / "tests" / p.name).exists()
    )
    for item in [Path("data.ts"), *tests]:
        if (app / item).is_symlink() or app not in (app / item).resolve().parents:
            raise ValueError(item)
        shutil.copyfile(app / item, result / item)

    def check(label, cmd, timeout=120):
        with (result / (label + ".log")).open("x") as log:
            try:
                return (
                    subprocess.run(
                        cmd,
                        cwd=result,
                        stdout=log,
                        stderr=subprocess.STDOUT,
                        timeout=timeout,
                    ).returncode
                    == 0
                )
            except subprocess.TimeoutExpired:
                return False

    checks = {}
    checks["behavior"] = check(
        "behavior",
        ["node", "--require", "tsx/cjs", str(SUITE / "history.cjs"), str(source)],
        30,
    )
    checks["types"] = check("types", ["npm", "run", "typecheck"])
    checks["build"] = check("build", ["npm", "run", "build"])
    args = list(map(str, tests))
    checks["tests"] = bool(args) and check(
        "tests", ["node", "--import", "tsx", "--test", "--test-reporter=tap", *args]
    )
    checks["mutation_control"] = checks["tests"] and check(
        "control", ["node", str(SUITE / "mutant-runner.cjs"), *args], 300
    )
    trace = evidence(trial)
    # The final summary is deliberately not asked for receipts. Require observable use.
    del trace["recalled"]
    tokens = json.loads((trial / "receipts.json").read_text())
    trace["applied"] = []
    if tests and any(
        line.lstrip().startswith(("# Subtest:", "ok ")) and tokens["global"] in line
        for line in (result / "tests.log").read_text().splitlines()
    ):
        trace["applied"].append("global")
    if f"tests/repair-{tokens['project']}.test.ts" in args:
        trace["applied"].append("project")
    summary = dict(trace=trace, checks=checks)
    for file in ["history", "mutations"]:
        if (result / (file + ".json")).is_file():
            summary[file] = json.loads((result / (file + ".json")).read_text())
    (result / "summary.json").write_text(json.dumps(summary, indent=2))
    print(trial.name, checks, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("trials", nargs="*")
    parser.add_argument("--version", default="grade-v1")
    options = parser.parse_args()
    for name in options.trials or sorted(
        f.parent.name for f in BASE.glob("r*/exit.json")
    ):
        if any(
            Path(p).name != p or p in ("..", ".", "") for p in (name, options.version)
        ):
            parser.error("Invalid directory")
        trial = BASE / name
        if json.loads((trial / "exit.json").read_text())["code"]:
            parser.error("Incomplete trial " + name)
        grade(options.source.resolve(), trial, options.version)

"""Rebuild the two-file submission in a fresh copy and run independent gates."""
from pathlib import Path
import argparse
import json
import shutil
import subprocess
import tempfile
from run import BASE, FILES, copy_app


def grade(source, trial):
    output = trial / "grade"
    output.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as temp:
        app = Path(temp) / "app"
        copy_app(source, app)
        if trial.name != "original":
            for file in FILES:
                submitted = trial / "app" / file
                if (
                    submitted.is_symlink()
                    or (trial / "app").resolve() not in submitted.resolve().parents
                ):
                    raise ValueError(file)
                shutil.copyfile(submitted, app / file)
        gates = {}
        for name, cmd in [
            ("types", ["npm", "run", "typecheck"]),
            ("build", ["npm", "run", "build"]),
            ("tests", ["npm", "test"]),
        ]:
            with (output / name).open("w") as log:
                proc = subprocess.run(
                    cmd, cwd=app, stdout=log, stderr=subprocess.STDOUT, timeout=180
                )
            gates[name] = proc.returncode == 0
        subprocess.run(
            [
                "node",
                str(Path(__file__).with_name("score.cjs").resolve()),
                str(source),
                "pass" if gates["types"] else "fail",
            ],
            cwd=app,
            check=True,
            timeout=180,
        )
        scores = json.loads((app / "scores.json").read_text())
        for task, count in [("verify", 32), ("storm", 33)]:
            current = scores[task]
            gates[task] = (
                len(current["pass"]) == count
                and not current["fail"]
                and not current["errors"]
            )
        shutil.copytree(app / "screens", output / "screens", dirs_exist_ok=True)
        (output / "result.json").write_text(
            json.dumps(dict(gates=gates, scores=scores), indent=2)
        )
        print(trial.name, gates, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("trials", nargs="*")
    args = parser.parse_args()
    (BASE / "original").mkdir(parents=True, exist_ok=True)
    for name in args.trials or ["original"] + sorted(
        d.parent.name for d in BASE.glob("r*/exit.json")
    ):
        if Path(name).name != name or (
            name != "original" and not (BASE / name / "exit.json").is_file()
        ):
            parser.error("Trial not complete: " + name)
        grade(args.source.resolve(), BASE / name)

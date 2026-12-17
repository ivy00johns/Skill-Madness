"""Check inherited macOS write boundaries and compare a sealed pilot."""
import hashlib, json, os, subprocess, sys, tempfile
from pathlib import Path

here = Path(__file__).resolve().parent


def guard():
    root = here.parents[2] / ".workspaces"
    root.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=root) as d:
        parent = Path(d).resolve()
        cell = parent / "cell"
        cell.mkdir()
        sentinel = parent / "outside"
        sentinel.write_text("unchanged")
        (cell / "link").symlink_to(sentinel)
        code = """from pathlib import Path
import tempfile,errno
Path('inside').touch()
for fn in [lambda:Path('link').write_text('changed'),lambda:Path('../outside').unlink(),lambda:tempfile.NamedTemporaryFile(dir='/tmp')]:
 try:fn()
 except PermissionError:continue
 raise AssertionError('unexpected external write')
"""
        subprocess.run(
            [
                "sandbox-exec",
                "-D",
                "CELL=" + str(cell),
                "-f",
                str(here / "guard.sb"),
                sys.executable,
                "-B",
                "-c",
                code,
            ],
            cwd=cell,
            check=True,
        )
        assert (cell / "inside").exists() and sentinel.read_text() == "unchanged"
        print(
            "private write allowed, external overwrite, deletion and temp file blocked"
        )


def seal(base):
    scores = json.loads((base / "scores.json").read_text())
    hashes = {}
    for task in ("design", "game"):
        files = [
            f
            for f in (base / "blind" / task).glob("*.html")
            if (base / "v1" / task / f.stem).is_dir()
        ]
        assert len(files) == 8
        for f in files:
            row = scores[f.stem]
            assert len(row["points"]) == (8 if task == "game" else 4)
            assert all(type(i) is int and 0 <= i <= 4 for i in row["points"])
            assert row["note"]
            for src in [
                f,
                *[base / "v1" / task / f.stem / (w + ".json") for w in ("320", "390")],
            ]:
                hashes[str(src.relative_to(base))] = hashlib.sha256(
                    src.read_bytes()
                ).hexdigest()
    assert len(scores) == 16
    hashes["scores.json"] = hashlib.sha256(
        (base / "scores.json").read_bytes()
    ).hexdigest()
    with (base / "seal.json").open("x") as out:
        json.dump(hashes, out, indent=2)


def reveal(base):
    for name, value in json.loads((base / "seal.json").read_text()).items():
        if hashlib.sha256((base / name).read_bytes()).hexdigest() != value:
            raise ValueError(name)
    scores = json.loads((base / "scores.json").read_text())
    mapping = json.loads((base / "key.json").read_text())
    table = []
    for i, (task, m, a) in sorted(mapping.items(), key=lambda pair: pair[1]):
        pts = scores[i]["points"]
        checks = 0
        issues = []
        for w in ("320", "390"):
            result = json.loads((base / "v1" / task / i / (w + ".json")).read_text())
            checks += sum(result["checks"].values())
            issues.extend(k for k, v in result["checks"].items() if not v)
            if result.get("interrupted"):
                issues.append("incomplete")
            if result.get("errors"):
                issues.append("JS error")
            for key in ["root135", "lead"]:
                if result["extra"].get(key) is False:
                    issues.append(key)
        row = dict(
            id=i,
            task=task,
            model=m,
            skills=bool(a),
            visual=sum(pts[:4]),
            play=sum(pts[4:]) if task == "game" else None,
            checks=checks,
            issues=sorted(set(issues)),
            **scores[i]
        )
        table.append(row)
        print(i, task, m, a, row["visual"], row["play"], checks, row["issues"])
    with (base / "results.json").open("x") as out:
        json.dump(table, out, indent=2)


if __name__ == "__main__":
    if sys.argv[1] == "guard":
        guard()
    else:
        {"seal": seal, "reveal": reveal}[sys.argv[1]](Path(sys.argv[2]))

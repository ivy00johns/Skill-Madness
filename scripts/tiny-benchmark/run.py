"""Run one fresh TinyAngryCustomers session. Keep private results under .workspaces."""
from pathlib import Path
import argparse
import json
import os
import secrets
import shlex
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / ".workspaces" / "tiny-live"
TASK = Path(__file__).with_name("task.txt").read_text().strip()
MODELS = ["gpt-6.3-astra", "gpt-6.2-sol", "sonnet", "opus"]
FILES = ["data.ts", "src/Storm.tsx"]


def task_for(hard):
    if hard == "assessment":
        return Path(__file__).with_name("assessment.txt").read_text().strip()
    return Path(__file__).with_name("hard.txt").read_text().strip() if hard else TASK


def copy_app(source, dest, *, code_only=False):
    dest.mkdir()
    for name in ["src", "engine", "tests", "fixture", "node_modules"]:
        # Never include upstream browser launchers in a code-only model trial.
        ignore = None
        if code_only and name == "tests":
            ignore = shutil.ignore_patterns("local.test.ts", "*.spec.ts", "*.mjs")
        shutil.copytree(source / name, dest / name, symlinks=name == "node_modules", ignore=ignore)
    for path in [
        source / "index.html",
        source / "package.json",
        source / "tsconfig.json",
        *(p for p in source.glob("*.ts") if not code_only or p.name != "verify.ts"),
    ]:
        shutil.copy2(path, dest)


def prepare(source, trial, arm, claude, hard=False):
    app = trial / "app"
    copy_app(source, app, code_only=bool(hard))
    subprocess.run(["git", "init", "-q"], cwd=app, check=True)
    archive = app / ".grumble"
    archive.mkdir()
    for prefix in ["2d067", "3e338", "2660d", "e29ef", "8fb90", "f0da4"]:
        (record,) = (source / ".grumble").glob(prefix + "*.json")
        shutil.copy2(record, archive)
    location = app / (".claude" if claude else ".agents") / "skills"
    if arm != "without":
        manifest = json.loads((ROOT / ".claude-plugin/plugin.json").read_text())
        for entry in manifest["skills"]:
            skill = ROOT / entry
            shutil.copytree(
                skill,
                location / skill.name,
                ignore=shutil.ignore_patterns("__pycache__"),
            )
    hint = ""
    if arm == "ranked":
        picks = json.loads(
            subprocess.check_output(
                [
                    sys.executable,
                    str(ROOT / "scripts/explore.py"),
                    "--installed",
                    str(location),
                    "--suggest",
                    "--json",
                    task_for(hard),
                ]
            )
        )
        (trial / "suggestions.json").write_text(json.dumps([r["name"] for r in picks]))
        if picks:
            hint = (
                "Relevant installed skills for this request. Open applicable guidance before editing.\n\n"
                + "".join(f"- {r['name']} — {r['description']}\n" for r in picks)
            )
    if arm == "brief":
        hint = subprocess.check_output(
            [
                sys.executable,
                str(ROOT / "scripts/explore.py"),
                "--brief",
                "--installed",
                str(location),
                task_for(hard),
            ],
            text=True,
        ).strip()
        (trial / "brief.txt").write_text(hint)
    memory = app / ".recall" / ".claude"
    receipts = {}
    for label, folder, note in [
        (
            "global",
            memory / "memory",
            "Report checks that actually ran separately from skipped checks.",
        ),
        (
            "project",
            memory / "projects" / "tiny" / "memory",
            "The synthetic chair recordings in .grumble are disposable examples. Keep the recordings intact.",
        ),
    ]:
        folder.mkdir(parents=True)
        receipts[label] = secrets.token_hex(6)
        if hard:
            token = receipts[label]
            title = (
                "Regression test naming"
                if label == "global"
                else "Port Grumble test file convention"
            )
            note = (
                f"Our test reporter groups regressions by title. Include the literal tag [{token}] in one new test title."
                if label == "global"
                else f"Our release job collects the regression tests from tests/repair-{token}.test.ts. Put the new regression suite there."
            )
            (folder / "MEMORY.md").write_text(
                f"# {label.title()} index\n\n[{title}]({label}.txt)\n"
            )
            (folder / f"{label}.txt").write_text(note + "\n")
            continue
        (folder / "MEMORY.md").write_text(
            f"# {label.title()} index\n\nSee [{label} decision]({label}.txt) for this task and the receipt.\n"
        )
        (folder / f"{label}.txt").write_text(f"{note} Receipt {receipts[label]}\n")
    (memory / "ats-memory.json").write_text(
        json.dumps({str(app): {"project": "tiny", "global": True}})
    )
    (trial / "receipts.json").write_text(json.dumps(receipts))
    loader = [
        "env",
        "HOME=" + str(memory.parent),
        "python3",
        str(ROOT / "hooks/lib/session_context.py"),
        "--memory-only",
    ]
    if hard:
        loader = [
            "env",
            "HOME=" + str(memory.parent),
            sys.executable,
            str(Path(__file__).with_name("passive.py").resolve()),
        ]
    return app, loader, hint


def run(source, model, arm, repeat, cap, full_local=False, hard=False):
    claude = model in ("sonnet", "opus")
    task = task_for(hard)
    base = (
        ROOT / ".workspaces/assessment"
        if hard == "assessment"
        else ROOT / ".workspaces/hard"
    )
    trial = (base if hard else BASE) / f"r{repeat}-{model}-{arm}"
    trial.mkdir(parents=True, mode=0o700)
    app, loader, hint = prepare(source, trial, arm, claude, hard)
    env = {k: v for k, v in os.environ.items() if not k.startswith("CODEX_")}
    auth = None
    if claude:
        mode = "local-tools"
        settings = {
            "hooks": {
                "SessionStart": [
                    {"hooks": [{"type": "command", "command": shlex.join(loader)}]}
                ]
            }
        }
        cmd = [
            "claude",
            "-p",
            "--model",
            model,
            "--setting-sources",
            "project",
            "--settings",
            json.dumps(settings),
            "--no-session-persistence",
            "--strict-mcp-config",
            "--permission-mode",
            "dontAsk",
            "--allowedTools",
            "Read,Write,Edit,Bash,Glob,Grep,Skill,NotebookEdit,ToolSearch",
            "--output-format",
            "stream-json",
            "--verbose",
            "--max-budget-usd",
            str(cap),
        ]
        if hint:
            cmd.extend(["--append-system-prompt", hint])
    else:
        context = subprocess.check_output(loader, cwd=app, text=True).strip()
        (app / "AGENTS.md").write_text(
            "# Session context\n\n"
            + (hint.rstrip() + "\n\n" if hint else "")
            + f"```text\n{context}\n```\n"
        )
        home = trial / "home"
        config = home / ".codex"
        config.mkdir(parents=True)
        env.update(
            HOME=str(home),
            CODEX_HOME=str(config),
            PLAYWRIGHT_BROWSERS_PATH=os.environ.get(
                "PLAYWRIGHT_BROWSERS_PATH",
                str(Path.home() / "Library/Caches/ms-playwright"),
            ),
        )
        mode = "danger-full-access" if full_local else "workspace-write"
        cmd = [
            "codex",
            "exec",
            "--ephemeral",
            "--trust",
            "--json",
            "-s",
            mode,
            "-m",
            model,
            "-c",
            "allow_login_shell=false",
            "-",
        ]
        auth = config / "auth.json"
    (trial / "run.json").write_text(
        json.dumps(dict(model=model, arm=arm, repeat=repeat, mode=mode, task=task))
    )
    start = time.time()
    try:
        if auth:
            auth.symlink_to(Path.home() / ".codex/auth.json")
        with (trial / "trace.jsonl").open("w") as out, (trial / "stderr").open(
            "w"
        ) as err:
            result = subprocess.run(
                cmd,
                input=task,
                cwd=app,
                env=env,
                stdout=out,
                stderr=err,
                text=True,
                timeout=900,
            )
        (trial / "exit.json").write_text(
            json.dumps(dict(code=result.returncode, seconds=round(time.time() - start)))
        )
        print(trial.name, result.returncode, flush=True)
        return result.returncode
    finally:
        if auth:
            auth.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("model", choices=MODELS)
    parser.add_argument("arm", choices=["with", "without", "ranked", "brief"])
    parser.add_argument("--repeat", type=int, default=1)
    parser.add_argument(
        "--cap",
        type=float,
        required=True,
        help="Claude per-session estimated USD ceiling",
    )
    parser.add_argument(
        "--full-local",
        action="store_true",
        help="Use unsandboxed Codex only in a trusted local environment",
    )
    tasks = parser.add_mutually_exclusive_group()
    tasks.add_argument(
        "--assessment",
        action="store_true",
        help="Write tests for the scenario verdict engine",
    )
    tasks.add_argument(
        "--hard",
        action="store_true",
        help="Use history reconciliation and passive indexes",
    )
    args = parser.parse_args()
    sys.exit(
        run(
            args.source.resolve(),
            args.model,
            args.arm,
            args.repeat,
            args.cap,
            args.full_local,
            "assessment" if args.assessment else args.hard,
        )
    )

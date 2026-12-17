"""Paired raw-output pilot on macOS. Keep private key and traces separate from review."""
import concurrent.futures, json, os, random, re, secrets, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
models = ["gpt-6.3-astra", "gpt-6.2-sol", "opus", "sonnet"]
suffix = """
Deliver only the complete self-contained index.html from <!doctype html> through </html>, no fences or commentary. Offline inline HTML/CSS/JS, system fonts only. No tools, external resources, navigation, storage, network, browser, imports, files, delegation or follow-up questions. No names of models, skills or benchmarks. If supplied, use relevant guidance silently within these constraints. No process report."""


def sandbox(work):
    return ["sandbox-exec", "-D", "CELL=" + str(work), "-f", str(HERE / "guard.sb")]


def evaluation_env():
    # macOS Claude needs USER to identify the signed-in Keychain account.
    return {
        k: os.environ[k]
        for k in ("HOME", "PATH", "USER", "LANG", "SHELL")
        if k in os.environ
    }


def claude_command(env, work):
    sys.path.insert(0, str(ROOT / "skills/meta/skill-eval/scripts"))
    from claude_account import checked_claude
    return checked_claude(env, work, prefix=sandbox(work))


def run(key, case):
    task, m, arm = case
    cell = base / key
    cell.mkdir()
    work = cell / "work"
    work.mkdir()
    prompt = (HERE / (task + ".txt")).read_text() + suffix
    if arm:
        skill = (
            ROOT
            / "skills/workflows"
            / ("design-studio" if task == "design" else "gaming-studio")
            / "SKILL.md"
        )
        prompt = "<guidance>\n" + skill.read_text() + "\n</guidance>\n" + prompt
    (cell / "prompt").write_text(prompt)
    env = evaluation_env()
    env.update(
        TMPDIR=str(work) + "/",
        CLAUDE_CODE_DISABLE_AUTO_MEMORY="1",
        CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1",
    )
    auth = None
    if m in ["opus", "sonnet"]:
        cmd = [
            *claude_command(env, work),
            "-p",
            "--model",
            m,
            "--tools",
            "",
            "--no-session-persistence",
            "--strict-mcp-config",
            "--disable-slash-commands",
            "--setting-sources",
            "project",
            "--settings",
            '{"disableAllHooks":true}',
            "--permission-mode",
            "dontAsk",
            "--output-format",
            "json",
            "--max-budget-usd",
            "3",
        ]
    else:
        home = work / ".codex"
        home.mkdir()
        auth = home / "auth.json"
        auth.symlink_to(Path.home() / ".codex/auth.json")
        env.update(HOME=str(work), CODEX_HOME=str(home))
        cmd = [
            *sandbox(work),
            "codex",
            "exec",
            "--skip-git-repo-check",
            "--ephemeral",
            "--ignore-user-config",
            "--json",
            "-s",
            "read-only",
            "-m",
            m,
        ]
        for flag in [
            "hooks",
            "shell_tool",
            "unified_exec",
            "multi_agent",
            "shell_snapshot",
        ]:
            cmd.extend(["--disable", flag])
        cmd.append("-")
    try:
        result = subprocess.run(
            cmd,
            input=prompt,
            text=True,
            cwd=work,
            env=env,
            capture_output=True,
            timeout=1200,
        )
        (cell / "trace").write_text(result.stdout)
        (cell / "err").write_text(result.stderr)
        if result.returncode:
            raise ValueError("cli")
        if auth:
            events = [json.loads(s) for s in result.stdout.splitlines()]
            items = [e["item"] for e in events if e["type"] == "item.completed"]
            if events[-1]["type"] != "turn.completed" or any(
                i["type"] not in ["agent_message", "reasoning", "error"] for i in items
            ):
                raise ValueError("tools")
            html = [i["text"] for i in items if i["type"] == "agent_message"][-1]
        else:
            j = json.loads(result.stdout)
            if j["is_error"] or j["num_turns"] != 1 or j.get("permission_denials"):
                raise ValueError("turns")
            html = j["result"]
        html = html.strip()
        if not re.fullmatch(r"<!doctype html>.*</html>", html, re.I | re.S):
            raise ValueError("format")
        (base / "blind" / task / (key + ".html")).write_text(html)
        print(key, "complete", flush=True)
        return True
    except Exception as e:
        print(key, "failed", type(e).__name__, str(e)[:35], flush=True)
    finally:
        if auth:
            auth.unlink(missing_ok=True)


if __name__ == "__main__":
    from verify import guard

    guard()
    os.umask(0o077)
    base = Path(sys.argv[1]).resolve()
    if not base.is_relative_to(ROOT / ".workspaces") or base == ROOT / ".workspaces":
        raise ValueError("Use a new folder under the checkout .workspaces")
    # Refuse an incomplete checkout before starting any paid jobs.
    for studio in ("gaming-studio", "design-studio"):
        if not (ROOT / "skills/workflows" / studio / "SKILL.md").is_file():
            raise SystemExit(f"Missing required skill {studio}")
    base.mkdir()
    claude_command(evaluation_env(), base)
    jobs = [(t, m, a) for t in ("game", "design") for m in models for a in (0, 1)]
    random.SystemRandom().shuffle(jobs)
    mapping = {secrets.token_hex(4): j for j in jobs}
    (base / "key.json").write_text(json.dumps(mapping))
    for task in ("game", "design"):
        (base / "blind" / task).mkdir(parents=True)
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        results = list(pool.map(lambda kv: run(*kv), mapping.items()))
    if not all(results):
        raise SystemExit(1)

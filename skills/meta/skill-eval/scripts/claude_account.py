"""Pin paid Claude evaluations to the caller's locally enrolled subscription."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess


def checked_claude(env, cwd, *, prefix=(), targets=()):
    """Validate immediately before launching, using the child's exact environment."""
    home = Path.home()
    config = os.environ.get("CLAUDE_CONFIG_DIR")
    work_dirs = (home / ".claude-work", home / ".andon/agent/state/accounts/claude-work")
    if config and Path(config) in work_dirs:
        account, plan = "work", "team"
    elif config == str(home / ".claude") or (
        config is None and os.environ.get("CLAUDECODE") == "1"
        and os.environ.get("CLAUDE_CODE_ENTRYPOINT") != "claude-desktop"
        and not any(os.environ.get(k) for k in (
            "CLAUDE_CODE_OAUTH_TOKEN", "CLAUDE_CODE_OAUTH_TOKEN_FILE_DESCRIPTOR",
            "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_API_KEY",
        ))
    ):
        account, plan = "personal", "pro"
    else:
        raise RuntimeError("Unidentified Claude caller. Select the intended CLAUDE_CONFIG_DIR.")

    paths = (Path.cwd(), cwd, __file__, os.getenv("CLAUDE_PROJECT_DIR", ""),
             os.getenv("INIT_CWD", ""), *targets)
    if account == "personal" and (
        any(k.startswith(("ANDON_", "KANBAN_")) for k in os.environ)
        or any(re.search(r"(^|[/_.-])andon([/_.-]|$)", str(p), re.I) for p in paths)
    ):
        raise RuntimeError("Andon evaluations require Claude Work")

    # A filtered child must never inherit an alternate credential or a different HOME.
    for key in list(env):
        if key.startswith(("ANTHROPIC_", "CLAUDE_CODE_OAUTH_", "CLAUDE_CODE_USE_")):
            del env[key]
    env["HOME"] = str(home)
    if account == "work":
        env["CLAUDE_CONFIG_DIR"] = config
    else:
        env.pop("CLAUDE_CONFIG_DIR", None)  # default login uses ~/.claude.json

    pins = home / ".config/skill-madness/claude-identities-v1.json"
    if not pins.is_file():
        raise RuntimeError(f"Missing Claude identity pins at {pins}")
    expected = json.loads(pins.read_text())[account]
    binary = shutil.which("claude", path=env.get("PATH"))
    if not binary:
        raise RuntimeError("Claude CLI unavailable")
    command = [*prefix, os.path.abspath(binary)]
    status = subprocess.run(
        [*command, "auth", "status", "--json"], cwd=cwd, env=env,
        capture_output=True, text=True, check=True, timeout=20,
    )
    login = json.loads(status.stdout)
    if not (
        login.get("loggedIn") is True and login.get("authMethod") == "claude.ai"
        and login.get("subscriptionType") == plan
        and all(expected[k] and login.get(k) == expected[k] for k in ("email", "orgId"))
    ):
        raise RuntimeError(f"Claude {account} subscription unavailable or mismatched")
    return command

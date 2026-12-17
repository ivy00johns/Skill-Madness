import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import run


class Accounts(unittest.TestCase):
    def setUp(self):
        (run.ROOT / ".workspaces").mkdir(exist_ok=True)
        tmp = tempfile.TemporaryDirectory(dir=run.ROOT / ".workspaces")
        self.addCleanup(tmp.cleanup)
        home = self.home = Path(tmp.name)
        self.enterContext(patch.dict(os.environ, {"HOME": str(home)}, clear=True))
        self.enterContext(patch("shutil.which", return_value="/fake/claude"))
        self.enterContext(patch.object(run, "base", home, create=True))
        pins = home / ".config/skill-madness/claude-identities-v1.json"
        pins.parent.mkdir(parents=True)
        self.ids = {k: {"email": k + "@example.org", "orgId": k} for k in ("work", "personal")}
        pins.write_text(json.dumps(self.ids))
        self.cli = self.enterContext(patch.object(run.subprocess, "run"))

    def status(self, account):
        self.cli.return_value.stdout = json.dumps(dict(
            self.ids[account], loggedIn=True, authMethod="claude.ai",
            subscriptionType="team" if account == "work" else "pro",
        ))

    def test_work(self):
        self.status("work")
        for path in (".claude-work", ".andon/agent/state/accounts/claude-work"):
            config = str(self.home / path)
            os.environ.update(CLAUDE_CONFIG_DIR=config, ANDON_ROOM_ID="room")
            env = {}
            run.claude_command(env, self.home)
            self.assertEqual(env, {"CLAUDE_CONFIG_DIR": config, "HOME": str(self.home)})

    def test_personal(self):
        self.status("personal")
        os.environ["CLAUDECODE"] = "1"
        env = {}
        run.claude_command(env, self.home)
        self.assertNotIn("CLAUDE_CONFIG_DIR", env)
        self.status("work")
        with self.assertRaises(RuntimeError):
            run.claude_command({}, self.home)

    def test_unidentified_or_andon_personal(self):
        for context in ({}, {"CLAUDE_CONFIG_DIR": "/unknown"},
                        {"CLAUDECODE": "1", "KANBAN_RUN_ID": "card"},
                        {"CLAUDECODE": "1", "CLAUDE_PROJECT_DIR": "/Work/andon"},
                        {"CLAUDECODE": "1", "CLAUDE_CODE_ENTRYPOINT": "claude-desktop"}):
            with patch.dict(os.environ, context), self.assertRaises(RuntimeError):
                run.claude_command({}, self.home)
        self.cli.assert_not_called()

    def test_wrong_login_never_starts_generation(self):
        os.environ["CLAUDE_CONFIG_DIR"] = str(self.home / ".claude-work")
        self.status("personal")
        with self.assertRaises(RuntimeError):
            run.run("trial", ("game", "opus", 0))
        self.cli.assert_called_once()
        self.assertEqual(self.cli.call_args.args[0][-3:], ["auth", "status", "--json"])

    def test_auth_failure(self):
        os.environ["CLAUDE_CONFIG_DIR"] = str(self.home / ".claude-work")
        self.cli.side_effect = OSError("unavailable")
        with self.assertRaises(OSError):
            run.run("trial", ("design", "sonnet", 0))
        self.cli.assert_called_once()

    def test_wrong_team_and_alternate_credentials(self):
        os.environ["CLAUDE_CONFIG_DIR"] = str(self.home / ".claude-work")
        self.status("work")
        env = {"ANTHROPIC_API_KEY": "ignored", "CLAUDE_CODE_OAUTH_TOKEN": "ignored"}
        run.claude_command(env, self.home)
        self.assertEqual(set(env), {"HOME", "CLAUDE_CONFIG_DIR"})
        self.ids["work"]["orgId"] = "wrong-team"
        self.status("work")
        with self.assertRaises(RuntimeError):
            run.claude_command(env, self.home)

    def test_generation_uses_checked_environment(self):
        os.environ["CLAUDE_CONFIG_DIR"] = str(self.home / ".claude-work")
        self.status("work")
        auth = self.cli.return_value
        from types import SimpleNamespace
        reply = json.dumps(dict(is_error=False, num_turns=1, result="<!doctype html></html>"))
        self.cli.side_effect = [auth, SimpleNamespace(stdout=reply, stderr="", returncode=0)]
        (self.home / "blind/design").mkdir(parents=True)
        self.assertTrue(run.run("trial", ("design", "sonnet", 0)))
        check, generation = self.cli.call_args_list
        self.assertEqual(check.args[0][:-3], generation.args[0][:len(check.args[0])-3])
        self.assertEqual(check.kwargs["env"], generation.kwargs["env"])
        self.assertEqual(generation.kwargs["env"]["CLAUDE_CONFIG_DIR"], os.environ["CLAUDE_CONFIG_DIR"])

    def test_startup_preserves_keychain_user_without_inheriting_credentials(self):
        import runpy

        os.environ.update(
            USER="tester", PATH="/bin", CLAUDE_CONFIG_DIR=str(self.home / ".claude-work"),
            ANTHROPIC_API_KEY="ignored", CLAUDE_CODE_OAUTH_TOKEN="ignored",
        )
        # Stop at the first auth check, before any worker can start.
        self.cli.side_effect = OSError("preflight reached")
        with patch("verify.guard"), patch("os.umask"), patch.object(Path, "is_file", return_value=True), \
                patch("sys.argv", ["run.py", str(self.home / "trial")]):
            with self.assertRaisesRegex(OSError, "preflight reached"):
                runpy.run_path(run.__file__, run_name="__main__")
        self.cli.assert_called_once()
        self.assertEqual(self.cli.call_args.args[0][-3:], ["auth", "status", "--json"])
        env = self.cli.call_args.kwargs["env"]
        self.assertEqual(env["USER"], "tester")
        self.assertEqual(env["CLAUDE_CONFIG_DIR"], os.environ["CLAUDE_CONFIG_DIR"])
        self.assertNotIn("ANTHROPIC_API_KEY", env)
        self.assertNotIn("CLAUDE_CODE_OAUTH_TOKEN", env)

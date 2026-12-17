"""Check the opt-in delivery path without credentials or model calls."""
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SUITE = ROOT / "scripts/tiny-benchmark"
sys.path.insert(0, str(SUITE))
from evidence import extract  # noqa: E402


def submit(installed, prompt, event="UserPromptSubmit"):
    result = subprocess.run(
        [sys.executable, str(ROOT / "scripts/skill-brief.py"), "--installed", str(installed)],
        input=json.dumps(dict(hook_event_name=event, prompt=prompt)),
        text=True, capture_output=True, check=True,
    )
    if not result.stdout:
        return ""
    payload = json.loads(result.stdout)["hookSpecificOutput"]
    assert payload["hookEventName"] == "UserPromptSubmit"
    return payload["additionalContext"]


def test_brief_matches_user_install_and_respects_scope(tmp_path):
    for name in ["diagnose-loop", "playwright"]:
        source = ROOT / "skills/workflows" / name / "SKILL.md"
        target = tmp_path / name / "SKILL.md"
        target.parent.mkdir()
        shutil.copyfile(source, target)
    for task in ["hard.txt", "assessment.txt"]:
        prompt = (SUITE / task).read_text()
        message = submit(tmp_path, prompt)
        assert "diagnose-loop" in message
        assert str(tmp_path / "diagnose-loop/SKILL.md") in message
        assert "previously failing assertion" in message
        assert "playwright" not in message
        assert "memory" not in prompt.lower()
    assert not submit(tmp_path, "/help diagnose-loop")
    assert not submit(tmp_path, "diagnose-loop", "SessionStart")


def test_no_delivery_for_stale_or_uninstalled(tmp_path):
    assert not submit(tmp_path, "diagnose-loop")
    (tmp_path / "diagnose-loop").mkdir()
    (tmp_path / "diagnose-loop/SKILL.md").write_text("outdated")
    assert not submit(tmp_path, "diagnose-loop")


def test_read_tool_line_numbers_are_valid_evidence():
    call = dict(type="tool_use", id="r", name="Read",
                input={"file_path": ".claude/skills/diagnose-loop/SKILL.md"})
    result = dict(type="tool_result", tool_use_id="r", content="1\t---\n2\tname: diagnose-loop\n")
    events = [dict(type="assistant", message=dict(content=[call])),
              dict(type="user", message=dict(content=[result]))]
    assert extract(events, {})["skills"] == ["diagnose-loop"]

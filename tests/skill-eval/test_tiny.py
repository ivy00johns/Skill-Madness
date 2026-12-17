"""Offline checks only. Never run the paid CLIs in CI."""
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SUITE = ROOT / "scripts/tiny-benchmark"
sys.path.insert(0, str(SUITE))
from evidence import extract  # noqa: E402


def suggestions(text, *args):
    command = [sys.executable, str(ROOT / "scripts/explore.py"), "--suggest", "--json"]
    rows = json.loads(subprocess.check_output([*command, *args, text]))
    return [row["name"] for row in rows]


def test_discovery(tmp_path):
    assert set(suggestions((SUITE / "task.txt").read_text())) == {
        "diagnose-loop",
        "frontend-agent",
    }
    assert "frontend-agent" in suggestions("Build mobile React components")
    assert "diagnose-loop" in suggestions(
        "Debug verification that accepts invalid evidence"
    )
    assert "backend-agent" not in suggestions("backend-agent")
    assert not suggestions("Good morning")
    assert not suggestions("frontend-agent", "--installed", str(tmp_path))
    folder = tmp_path / "frontend-agent"
    folder.mkdir()
    (folder / "SKILL.md").write_text("stale")
    assert not suggestions("frontend-agent", "--installed", str(tmp_path))


def test_listing_and_final_claim_do_not_prove_reads():
    d = extract(
        [
            dict(subtype="init", skills=["frontend-agent"]),
            dict(type="result", result="abc"),
        ],
        {"project": "abc"},
    )
    assert d["listed"] == ["frontend-agent"]
    assert d["recalled"] == ["project"]
    assert not d["skills"] and not d["read"]


def test_merged_shell_read():
    event = dict(
        type="item.completed",
        item=dict(
            type="command_execution",
            command="cat .agents/skills/{frontend-agent,diagnose-loop}/SKILL.md",
            aggregated_output="abc\nname: frontend-agent\n",
        ),
    )
    d = extract([event], {"global": "abc", "project": "def"})
    assert d["skills"] == ["frontend-agent"]
    assert d["read"] == ["global"] and not d["recalled"]


def test_denied_skill():
    call = dict(
        type="tool_use", name="Skill", id="x", input={"skill": "frontend-agent"}
    )
    result = dict(type="tool_result", tool_use_id="x", is_error=True, content="denied")
    events = [
        dict(type="assistant", message=dict(content=[call])),
        dict(type="user", message=dict(content=[result])),
    ]
    assert not extract(events, {})["skills"]
    result["is_error"] = False
    assert extract(events, {})["skills"] == ["frontend-agent"]

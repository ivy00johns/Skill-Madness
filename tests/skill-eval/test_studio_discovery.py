"""Exercise natural requests through the installed catalog, including optional studios."""
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def test_studio_requests():
    requests = {"design-studio": "Redesign the search flow"}
    manifest = json.loads((ROOT / ".claude-plugin/plugin.json").read_text())
    if any(Path(skill).name == "gaming-studio" for skill in manifest["skills"]):
        requests["gaming-studio"] = "Make me a little browser game about a frog"
    for expected, prompt in requests.items():
        output = subprocess.check_output([
            sys.executable, str(ROOT / "scripts/explore.py"), "--suggest", "--json",
            "--installed", str(ROOT / "skills"), prompt,
        ], text=True)
        matches = json.loads(output)
        assert matches and matches[0]["name"] == expected, matches
        assert matches[0]["installed"] == "match"

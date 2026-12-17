"""Load trusted index text without a reminder to look up notes."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "hooks/lib"))
from session_context import memory, render  # noqa: E402

if __name__ == "__main__":
    indexes = memory(Path.cwd().resolve())
    if indexes:
        print(render(indexes).strip())

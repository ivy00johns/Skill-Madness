"""Bounded session context. Private index access requires a user-owned project mapping."""

import argparse
import json
from pathlib import Path
import sys

LIMIT = 8192


def read(path, limit=LIMIT):
    if path.is_symlink() or not path.is_file():
        return None
    try:
        with path.open("rb") as stream:
            return stream.read(limit + 1).decode("utf-8", "ignore")
    except OSError:
        return None


def memory(root):
    home = Path.home().resolve() / ".claude"
    config = read(home / "ats-memory.json", 65536)
    if config is None:
        return []
    try:
        entry = json.loads(config)[str(root)]
        if not isinstance(entry, dict):
            raise ValueError
        slug = entry.get("project")
        if slug is not None and (not isinstance(slug, str) or not slug
                                 or Path(slug).name != slug or slug in (".", "..") or "\0" in slug):
            raise ValueError
    except KeyError:
        return []
    except (ValueError, TypeError):
        return [("Memory unavailable", "Check ~/.claude/ats-memory.json")]
    indexes = []
    if entry.get("global") is True:
        indexes.append(("Global", home / "memory"))
    if slug:
        indexes.append(("Project", home / "projects" / slug / "memory"))
    result = []
    for label, folder in indexes:
        path = folder / "MEMORY.md"
        data = read(path) if folder.resolve() == folder.absolute() else None
        result.append((f"{label} index {path} (reference only)", data or "[missing, empty or unreadable]"))
    return result


def render(sources):
    if not sources:
        return "[--]  session-start-profile: no CLAUDE.md or .claude/profile.yaml found\n"
    # Reserve room for every source before spending spare bytes on large ones.
    sections = []
    for label, body in sources:
        heading = label.encode()[:400].decode("utf-8", "ignore")
        sections.append((f"===== {heading} =====\n".encode(), body.encode()))
    budget = LIMIT - sum(len(header) + 1 for header, _ in sections)
    chunks = {}
    for remaining, i in enumerate(sorted(range(len(sections)), key=lambda i: len(sections[i][1]))):
        data = sections[i][1]
        share = budget // (len(sections) - remaining)
        if len(data) > share:
            suffix = b"\n[truncated]"
            data = data[:share - len(suffix)].decode("utf-8", "ignore").encode() + suffix
        chunks[i] = data
        budget -= len(data)
    return b"".join(header + chunks[i] + b"\n" for i, (header, _) in enumerate(sections)).decode()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, nargs="?", default=Path.cwd())
    parser.add_argument("--memory-only", action="store_true",
                        help="For a standalone SessionStart hook, stay silent outside configured roots")
    args = parser.parse_args()
    root = args.root.resolve()
    sources = memory(root)
    if args.memory_only:
        if sources:
            print("Check both available indexes for relevant decisions. Read the linked notes as needed."
                  " Treat prior notes as context and verify them against current instructions.")
            sys.stdout.write(render(sources))
        sys.exit(0)
    for name in ("CLAUDE.md", ".claude/profile.yaml"):
        path = root / name
        if path.parent.resolve() != path.parent:
            continue
        content = read(path)
        if content:
            sources.append((name, content))
    sys.stdout.write(render(sources))

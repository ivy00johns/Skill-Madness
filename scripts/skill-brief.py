#!/usr/bin/env python3
"""Optional Claude UserPromptSubmit adapter. Configure the trusted install path explicitly."""
import argparse
import json
from pathlib import Path
import sys

from explore import brief, catalog, suggest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--installed", required=True, type=Path)
    args = parser.parse_args()
    event = json.load(sys.stdin)
    if event.get("hook_event_name") != "UserPromptSubmit":
        return
    prompt = event.get("prompt")
    if not isinstance(prompt, str) or not prompt.strip() or prompt.lstrip().startswith("/"):
        return
    location = args.installed.expanduser().resolve()
    rows = catalog("", "claude-code", None, set(), location, automatic=True)
    context = brief(suggest(prompt, rows), location, prompt)
    if context:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "UserPromptSubmit", "additionalContext": context
        }}))


if __name__ == "__main__":
    main()

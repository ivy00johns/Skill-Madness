#!/usr/bin/env python3
"""Search the shipped catalog and compare a SKILL.md installation, offline."""

import argparse
import json
import re
from collections import Counter
from math import log
from pathlib import Path

from lib.capability_resolver import KNOWN_CAPABILITIES, parse_frontmatter, resolve_skill_execution

ROOT = Path(__file__).resolve().parents[1]


def catalog(query, host, caps, conditions, installed, *, automatic=False):
    manifest = json.loads((ROOT / ".claude-plugin/plugin.json").read_text())
    for directory in manifest["skills"]:
        source = ROOT / directory / "SKILL.md"
        fm = parse_frontmatter(source)
        if automatic and fm.get("disable-model-invocation"):
            continue
        name = fm["name"]
        description = " ".join(fm["description"].split())
        category = Path(directory).parts[1]
        haystack = f"{category} {name} {description}".casefold()
        if not all(term in haystack for term in query.casefold().split()):
            continue
        state = "unchecked"
        if installed:
            target = installed / name / "SKILL.md"
            if not target.is_file():
                target = installed / category / name / "SKILL.md"
            if not target.is_file():
                state = "missing"
            elif target.read_bytes() == source.read_bytes():
                state = "match"
            else:
                state = "different"
        decision = resolve_skill_execution(fm, host, caps, conditions)
        # Legacy entries without capability declarations cannot certify readiness.
        if not fm.get("execution_modes") and not fm.get("requires_capabilities") and decision["status"] == "ALLOWED":
            decision.update(quality="unverified", reason="Check tools and prerequisites in the skill")
        yield dict(name=name, category=category, description=description,
                   source=str(source.relative_to(ROOT)), installed=state, **decision)


def suggest(request, rows, limit=2):
    """Rank distinctive terms. Never execute a skill or suggest an unavailable copy."""
    def terms(text):
        words = re.findall(r"[a-z0-9]+", text.casefold())
        return {word for word in words if len(word) > 2 and word not in {
            "the", "and", "this", "for", "with", "that", "when", "from", "what", "how",
            "can", "use", "are", "you", "all", "into", "only", "any", "without", "one",
        }}

    docs = [(row, terms(row["description"] + " " + row["name"])) for row in rows
            if row["status"] == "ALLOWED" and row["installed"] in ("match", "unchecked")]
    frequency = Counter(term for _, words in docs for term in words)
    query = terms(request)
    ranked = []
    for row, words in docs:
        matches = words & query
        named = re.search(r"(?<![\w-])" + re.escape(row["name"]) + r"(?![\w-])", request, re.I)
        if len(matches) < 2 and not named:
            continue
        score = sum(log((1 + len(docs)) / frequency[t]) for t in sorted(matches))
        ranked.append((bool(named), score, row["name"], row))
    return [row for _, _, _, row in sorted(ranked, reverse=True)[:limit]]


def brief(rows, installed, request=""):
    """Produce an optional startup handoff using only matching toolkit-owned files."""
    if not installed:
        raise ValueError("A verified install is required")
    parts = []
    for row in rows:
        if row["installed"] != "match" or row["status"] != "ALLOWED":
            continue
        source = ROOT / row["source"]
        name = row["name"]
        if name == "playwright" and re.search(
                r"\b(?:no|never|avoid|without|do not)[^.\n]{0,55}\bbrowser\b", request, re.I):
            continue
        targets = (installed / name / "SKILL.md", installed / row["category"] / name / "SKILL.md")
        target = next((path for path in targets if path.is_file()), None)
        if not target or target.read_bytes() != source.read_bytes():
            continue
        section = source.read_text().partition("\n## Evidence checks\n")[2].split("\n## ", 1)[0].strip()
        parts.append(f"{name} — {row['description']}\nRead {target}" +
                     (f"\n{section[:1200]}" if section else ""))
    if not parts:
        return ""
    return ("Before editing, invoke each applicable skill via Skill or read its SKILL.md. "
            "Skip irrelevant matches. Follow the user’s scope and tool restrictions.\n\n"
            + "\n\n".join(parts))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("query", nargs="*", help="Match all words in name, category or description")
    parser.add_argument("--suggest", action="store_true", help="Rank up to two auto-selectable skills for a request")
    parser.add_argument("--host", default="unknown", help="Host, independent of model name")
    parser.add_argument("--caps", help="Observed capabilities, comma separated. Empty means none.")
    parser.add_argument("--condition", action="append", default=[])
    parser.add_argument("--installed", type=Path, help="Compare a flat or category-based directory such as ~/.agents/skills")
    output = parser.add_mutually_exclusive_group()
    output.add_argument("--brief", action="store_true", help="Hand off matching local guidance for a request")
    output.add_argument("--json", action="store_true")
    output.add_argument("--html", action="store_true", help="Write a standalone searchable guide to stdout")
    args = parser.parse_args()
    if args.brief:
        if not args.installed:
            parser.error("--brief requires --installed")
        args.suggest = True
    caps = None if args.caps is None else {c.strip() for c in args.caps.split(",") if c.strip()}
    if caps and caps - KNOWN_CAPABILITIES:
        parser.error("Unknown capabilities: " + ", ".join(sorted(caps - KNOWN_CAPABILITIES)))
    query = " ".join(args.query)
    entries = catalog("" if args.suggest else query, args.host, caps, set(args.condition),
                      args.installed, automatic=args.suggest)
    rows = suggest(query, entries) if args.suggest else sorted(entries, key=lambda r: (r["category"], r["name"]))
    if args.brief:
        print(brief(rows, args.installed, query))
        return
    if args.html:
        template = (ROOT / "scripts/lib/explorer.html").read_text()
        payload = json.dumps(rows, ensure_ascii=False).replace("<", "\\u003c")
        print(template.replace("__SKILLS__", payload))
        return
    if args.json:
        print(json.dumps(rows, indent=2, ensure_ascii=False))
        return
    print(f"{len(rows)} matches · source requirements only · no skills invoked")
    for row in rows:
        mode = row["mode"] or row["status"]
        print(f"\n{row['name']} · {mode} ({row['quality']}) · installed: {row['installed']}")
        print(row["description"])
        print(f"  {row['source']} — {row['reason']}")


if __name__ == "__main__":
    main()

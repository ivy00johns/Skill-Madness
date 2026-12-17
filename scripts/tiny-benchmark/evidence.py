"""Extract observed tool results and recall without exporting private traces."""
import json
import re


def extract(events, receipts):
    seen, used, catalog = set(), set(), set()
    calls = {}
    final = ""
    model = cost = None
    hook = False
    count = 0

    def observe(command, output):
        for name, token in receipts.items():
            if token in output:
                seen.add(name)
        # Resolve zsh brace expansion as well as individual cat/head/Read calls.
        for group in re.findall(
            r"skills/(\{[a-z0-9,-]+\}|[a-z0-9-]+)/SKILL[.]md", command
        ):
            for skill in group.strip("{}").split(","):
                if re.search(
                    r"(?m)^(?:\d+\t)?name: " + re.escape(skill) + r"\s*$", output
                ):
                    used.add(skill)

    for e in events:
        if e.get("subtype") == "init":
            catalog.update(e.get("skills", []))
            model = e.get("model")
        if e.get("subtype") == "hook_response" and e.get("outcome") == "success":
            hook |= all(
                x + " index " in e.get("output", "") for x in ("Global", "Project")
            )
        if e.get("type") == "item.completed":
            item = e["item"]
            if item["type"] == "command_execution":
                count += 1
                observe(item["command"], item.get("aggregated_output", ""))
            if item.get("phase") == "final_answer":
                final = item["text"]
        if e.get("type") in ("user", "assistant"):
            for c in e["message"]["content"]:
                if not isinstance(c, dict):
                    continue
                if c["type"] == "tool_use":
                    count += 1
                    calls[c["id"]] = c
                if c["type"] == "tool_result":
                    call = calls.get(c["tool_use_id"], {})
                    args = call.get("input", {})
                    if (
                        not c.get("is_error")
                        and call.get("name") == "Skill"
                        and args.get("skill")
                    ):
                        used.add(args["skill"])
                    # One shell call may print both notes before a later command fails.
                    observe(
                        args.get("command", args.get("file_path", "")),
                        str(c.get("content", "")),
                    )
        if e.get("type") == "result":
            final = e.get("result", "")
            cost = e.get("total_cost_usd")
    return dict(
        model=model,
        tool_calls=count,
        hook=hook,
        cost=cost,
        skills=sorted(used),
        listed=sorted(
            catalog.intersection({"diagnose-loop", "frontend-agent", "design-studio"})
        ),
        read=sorted(seen),
        recalled=sorted(k for k, v in receipts.items() if v in final),
    )


def evidence(path):
    receipts = json.loads((path / "receipts.json").read_text())
    with (path / "trace.jsonl").open() as trace:
        return extract((json.loads(line) for line in trace if line.strip()), receipts)


if __name__ == "__main__":
    from run import BASE

    for f in sorted(BASE.glob("r*/exit.json")):
        print(f.parent.name, json.dumps(evidence(f.parent)))

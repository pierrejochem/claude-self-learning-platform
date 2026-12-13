#!/usr/bin/env python3
"""Where do the tokens go? Reads Claude Code's local transcripts of all projects.

usage: usage.py CLAUDE_HOME HUB DAYS PROPOSE(0|1)
The screen shows names (projects, tools, plugins). The proposal file in the hub
holds numbers and built-in tool names only.
"""
import collections
import datetime
import json
import os
import statistics
import sys
from pathlib import Path

SKILL_MARK = "Base directory for this skill: "
KEYS = ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens")


def collect(claude_home, days):
    since = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=days)
    stamp = since.strftime("%Y-%m-%dT%H:%M:%S")
    data = {
        "total": collections.Counter(), "projects": collections.Counter(),
        "results": collections.Counter(), "skills": collections.defaultdict(lambda: [0, 0]),
        "start": [], "sessions": 0, "used": set(),
        "images": 0, "automated": collections.Counter(),
    }
    seen_messages, seen_entries = set(), set()
    for path in sorted((claude_home / "projects").rglob("*.jsonl")):
        try:
            if path.stat().st_mtime < since.timestamp():
                continue
            main = path.parent.name != "subagents"
            read_file(path, stamp, main, data, seen_messages, seen_entries)
        except OSError:
            continue
    return data


def read_file(path, stamp, main, data, seen_messages, seen_entries):
    tools, first, automated = {}, True, False
    with open(path, encoding="utf-8", errors="replace") as lines:
        for line in lines:
            try:
                entry = json.loads(line)
                kind, message = entry["type"], entry["message"]
                if kind not in ("user", "assistant") or entry["timestamp"] < stamp:
                    continue
                content = message.get("content")
            except (ValueError, KeyError, TypeError, AttributeError):
                continue
            usage = message.get("usage")
            if usage and message.get("id") not in seen_messages:
                seen_messages.add(message.get("id"))
                values = [usage.get(key) or 0 for key in KEYS]
                data["total"].update(dict(zip(KEYS, values)), calls=1)
                data["projects"][entry.get("cwd", "?")] += sum(values)
                if main and first:
                    # SDK and headless runs start small and would hide what you pay at a prompt
                    automated = str(entry.get("entrypoint", "")).startswith("sdk")
                    if automated:
                        data["automated"]["sessions"] += 1
                    else:
                        data["start"].append(sum(values[:3]))
                    data["sessions"] += 1
                    first = False
                if automated:
                    data["automated"]["tokens"] += sum(values)
            # resumed sessions copy earlier entries into the new file
            uid = entry.get("uuid")
            fresh = uid is None or uid not in seen_entries
            seen_entries.add(uid)
            if isinstance(content, str):
                if "<command-name>/" in content:
                    data["used"].add(content.split("<command-name>/", 1)[1].split("<", 1)[0])
                continue
            for item in content or []:
                if isinstance(item, dict):
                    read_item(item, tools, fresh, data)


def read_item(item, tools, fresh, data):
    kind = item.get("type")
    if kind == "tool_use":
        name, args = item.get("name", "?"), item.get("input") or {}
        tools[item.get("id")] = name
        data["used"].add(name)
        for key in ("skill", "subagent_type"):
            if args.get(key):
                data["used"].add(str(args[key]))
    elif kind == "tool_result" and fresh:
        content = item.get("content")
        if isinstance(content, str):
            size = len(content)
        else:
            blocks = [b for b in content or [] if isinstance(b, dict)]
            data["images"] += sum(b.get("type") == "image" for b in blocks)
            size = sum(len(b.get("text", "")) for b in blocks)
        data["results"][tools.get(item.get("tool_use_id"), "?")] += size
    elif kind == "text" and fresh and str(item.get("text", "")).startswith(SKILL_MARK):
        folder = item["text"].split("\n", 1)[0][len(SKILL_MARK):]
        data["used"].add(folder)
        skill = data["skills"][os.path.basename(folder.rstrip("/"))]
        skill[0] += 1
        skill[1] += len(item["text"])


def unused_plugins(claude_home, used):
    try:
        settings = json.loads((claude_home / "settings.json").read_text(encoding="utf-8"))
        enabled = [key for key, on in settings.get("enabledPlugins", {}).items() if on]
    except (OSError, ValueError, AttributeError):
        return []
    unused = []
    for key in enabled:
        name, _, market = key.partition("@")
        marks = (name + ":", "mcp__plugin_%s_" % name, "/plugins/cache/%s/%s/" % (market, name))
        if not any(u.startswith(marks[:2]) or marks[2] in u for u in used):
            unused.append(key)
    return sorted(unused)


def findings(data, unused):
    """(title, evidence, suggestion) - nothing here may name a project, host, skill or plugin."""
    total, found = data["total"], []
    context = sum(total[key] for key in KEYS[:3])
    per_call = context // max(total["calls"], 1)
    start = int(statistics.median(data["start"])) if data["start"] else 0
    if start > 30000:
        found.append(("Large context before any work starts",
                      "median first call %d tokens over %d interactive sessions" % (start, len(data["start"])),
                      "Disable unused plugins and MCP servers; shorten global instruction files."))
    if unused:
        found.append(("Enabled plugins without visible use",
                      "%d plugin(s) with no skill, agent, command or MCP call" % len(unused),
                      "Run `clp usage` for the names. Check each: it may still act through hooks."))
    if per_call > 100000:
        found.append(("Long conversations", "average context %d tokens per call" % per_call,
                      "Start a new session (/clear) between unrelated tasks; delegate broad searches."))
    share = data["automated"]["tokens"] * 100 // max(sum(total[key] for key in KEYS), 1)
    if share >= 20:
        found.append(("Automated sessions use many tokens",
                      "%d%% of all tokens in %d SDK or headless sessions" % (share, data["automated"]["sessions"]),
                      "Check which tool starts them; give it a cheaper model or run it less often."))
    chars = sum(data["results"].values())
    for tool, size in data["results"].most_common(3):
        if size > 50000 and size * 4 > chars:
            label = "MCP tools" if tool.startswith("mcp__") else tool
            found.append(("Large tool results: %s" % label,
                          "%d of %d result characters" % (size, chars),
                          "Ask for less: filter, limit or read only the needed part."))
    skill_chars = sum(size for _, size in data["skills"].values())
    if skill_chars > 200000:
        found.append(("Heavy skill texts", "%d characters loaded by skills" % skill_chars,
                      "Shorten or disable the largest skills listed by `clp usage`."))
    return found


def report(data, unused, found, days):
    total = data["total"]
    print("Token use, all projects, last %d days (%d sessions)" % (days, data["sessions"]))
    for label, key in (("calls", "calls"), ("input", KEYS[0]), ("cache write", KEYS[1]),
                       ("cache read", KEYS[2]), ("output", KEYS[3])):
        print("  %-14s %12d" % (label, total[key]))
    if data["start"]:
        print("  %-14s %12d" % ("start context", int(statistics.median(data["start"]))))
    if data["automated"]["sessions"]:
        print("  %-14s %d sessions, %d tokens" % ("automated", data["automated"]["sessions"], data["automated"]["tokens"]))
    print("  %-14s %12d" % ("images", data["images"]))
    print("\nProjects (all tokens)")
    for name, size in data["projects"].most_common(10):
        print("  %-60s %12d" % (name, size))
    print("\nTool results (characters)")
    for name, size in data["results"].most_common(8):
        print("  %-40s %12d" % (name, size))
    print("\nSkill loads")
    for name, (count, size) in sorted(data["skills"].items(), key=lambda s: -s[1][1])[:8]:
        print("  %-40s %4dx %10d chars" % (name, count, size))
    if unused:
        print("\nEnabled plugins without visible use (they may still act through hooks)")
        for name in unused:
            print("  " + name)
    print("\nFindings")
    for title, evidence, suggestion in found:
        print("  - %s: %s. %s" % (title, evidence, suggestion))
    if not found:
        print("  none above the thresholds")


def propose(hub, found, days):
    today = datetime.date.today().isoformat()
    target = hub / "proposals" / ("usage-%s.md" % today)
    target.parent.mkdir(parents=True, exist_ok=True)
    parts = ["# Token usage proposals (%s, last %d days)\n\nNothing is applied without your approval.\n" % (today, days)]
    for number, (title, evidence, suggestion) in enumerate(found, 1):
        parts.append("## U-%04d - %s\n- status: proposed\n- date: %s\n- evidence: %s\n- suggestion: %s\n"
                     % (number, title, today, evidence, suggestion))
    target.write_text("\n".join(parts), encoding="utf-8")
    print("\nProposals written to %s" % target)


def main(claude_home, hub, days, write):
    claude_home, days = Path(claude_home), int(days)
    data = collect(claude_home, days)
    unused = unused_plugins(claude_home, data["used"]) if data["total"]["calls"] else []
    found = findings(data, unused)
    report(data, unused, found, days)
    if write == "1" and found:
        propose(Path(hub), found, days)


if __name__ == "__main__":
    main(*sys.argv[1:5])

#!/usr/bin/env python3
"""Claude Code hook: keep recorded mistakes from being repeated.

SessionStart lists the project's mistakes. PreToolUse denies the first call that
matches a mistake's `guard` regex and allows the retry. It never answers "allow",
so normal permissions stay in force. Never fails a session.

usage: mistakes.py                    hook, event as JSON on stdin
       mistakes.py --check FILE...    report invalid guard regexes
"""
import hashlib
import json
import os
import re
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))  # -I leaves it out
from learn_on_stop import STATE, project_root  # noqa: E402

LIMIT = 20  # entries listed at session start
WIDTH = 160  # characters per listed or quoted line


def entries(path):
    """Entries of a knowledge file as dicts; fenced code blocks are examples."""
    found, fenced = [], False
    with open(path, encoding="utf-8", errors="replace") as lines:
        for line in lines:
            if line.startswith("```"):
                fenced = not fenced
                continue
            if fenced:
                continue
            head = re.match(r"## ([A-Z]+-\d+)[\s:-]*(.*)", line)
            if head:
                found.append({"id": head.group(1), "title": head.group(2).strip()})
                continue
            field = re.match(r"- ([a-z_]+):\s*(.*)", line)
            if field and found:
                found[-1][field.group(1)] = field.group(2).strip()
    return found


def guard_of(entry):
    """The guard regex; backticks around it are markdown, not pattern."""
    return entry.get("guard", "").strip("`")


def session_start(mistakes):
    if not mistakes:
        return
    print("Recorded mistakes of this project, do not repeat them (.agent/knowledge/mistakes.md):")
    for entry in mistakes[-LIMIT:]:
        print(("- %s %s" % (entry["id"], entry["title"]))[:WIDTH])


def pre_tool_use(event, root, mistakes):
    args = event.get("tool_input") or {}
    target = args.get("command") or args.get("file_path") or args.get("notebook_path")
    if not target:
        return
    # once per session, agent, project and entry
    who = "%s %s %s" % (event["session_id"], event.get("agent_id") or "", root)
    who = hashlib.sha256(who.encode()).hexdigest()[:16]
    hits = []
    for entry in mistakes:
        try:
            if not guard_of(entry) or not re.search(guard_of(entry), target):
                continue
        except re.error:
            continue
        marker = STATE / ("guard-%s-%s" % (who, entry["id"]))
        if marker.exists():
            continue
        STATE.mkdir(parents=True, exist_ok=True)
        marker.touch()
        hits.append(("%s %s: %s" % (entry["id"], entry["title"], entry.get("why", "")))[: 3 * WIDTH])
    if not hits:
        return
    reason = (
        "This call matches a recorded mistake. %s Correct the call. "
        "If it is deliberate, repeat it unchanged and it will pass." % " ".join(hits)
    )
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": reason,
    }}))


def check(paths):
    bad = 0
    for path in paths:
        for entry in entries(path):
            try:
                re.compile(guard_of(entry))
            except re.error as error:
                print("  %s: %s has an invalid guard regex (%s)" % (path, entry["id"], error))
                bad = 1
    return bad


def main():
    event = json.load(sys.stdin)
    root = project_root(event["cwd"])
    if root is None:
        return
    path = root / ".agent" / "knowledge" / "mistakes.md"
    if not path.is_file():
        return
    mistakes = [e for e in entries(path) if not e.get("status", "").startswith("rejected")]
    if event.get("hook_event_name") == "SessionStart":
        session_start(mistakes)
    elif event.get("hook_event_name") == "PreToolUse":
        pre_tool_use(event, root, mistakes)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--check"]:
        sys.exit(check(sys.argv[2:]))
    try:
        main()
    except Exception as error:  # a hook must never break the session
        print("mistakes: %s" % error, file=sys.stderr)

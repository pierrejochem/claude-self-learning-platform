#!/usr/bin/env python3
"""Claude Code Stop hook: ask once per session for /learn after substantial work.

Never fails a session: on any unexpected input it stays silent.
"""
import json
import os
import re
import sys
import time
from pathlib import Path

EDIT_TOOLS = {"Edit", "Write", "NotebookEdit"}
STATE = Path(__file__).resolve().parent.parent / "state"
REASON = (
    "Self-learning platform: this session changed files or had repeated failures. "
    "Run the `learn` skill now (Skill tool, skill: \"learn\"). "
    "If there is no durable lesson, say so in one line."
)


def project_root(cwd):
    """Nearest directory with .agent/, never $HOME or above."""
    start = Path(cwd).resolve()
    home = Path.home().resolve()
    for directory in (start, *start.parents):
        if directory == home:
            return None
        if (directory / ".agent").is_dir():
            return directory
    return None


def transcript_lines(transcript):
    """The session's transcript plus those of its subagents, which do the edits when delegated."""
    main_file = Path(transcript)
    for path in [main_file, *sorted(main_file.with_suffix("").glob("subagents/*.jsonl"))]:
        with open(path, encoding="utf-8", errors="replace") as lines:
            yield from lines


def needs_learn(transcript, root):
    """A /learn turn re-reads the whole context, so ask only after substantial work."""
    edits, files, failed = 0, set(), 0
    for line in transcript_lines(transcript):
        try:
            content = json.loads(line)["message"]["content"]
        except (ValueError, KeyError, TypeError):
            continue
        if isinstance(content, str):
            if "<command-name>/learn</command-name>" in content:
                return False
            continue
        for item in content:
            if not isinstance(item, dict):
                continue
            if item.get("type") == "tool_result" and item.get("is_error"):
                failed += 1
            if item.get("type") != "tool_use":
                continue
            name, args = item.get("name"), item.get("input") or {}
            if name == "Skill" and args.get("skill") == "learn":
                return False
            if name in EDIT_TOOLS:
                path = args.get("file_path") or args.get("notebook_path")
                if path and root in Path(path).resolve().parents:
                    edits += 1
                    files.add(path)
    return len(files) >= 2 or edits >= 3 or failed >= 3 or (edits >= 1 and failed > 0)


def main():
    event = json.load(sys.stdin)
    if event.get("stop_hook_active"):
        return
    session = re.sub(r"[^A-Za-z0-9_-]", "", str(event["session_id"]))
    marker = STATE / ("learn-" + session)
    if not session or marker.exists():
        return
    root = project_root(event["cwd"])
    if root is None or not needs_learn(event["transcript_path"], root):
        return
    STATE.mkdir(parents=True, exist_ok=True)
    month_ago = time.time() - 30 * 86400
    for old in [*STATE.glob("learn-*"), *STATE.glob("guard-*")]:
        if old.stat().st_mtime < month_ago:
            os.remove(old)
    marker.touch()
    print(json.dumps({"decision": "block", "reason": REASON}))


if __name__ == "__main__":
    try:
        main()
    except Exception as error:  # a hook must never break the session
        print("learn_on_stop: %s" % error, file=sys.stderr)

#!/usr/bin/env python3
"""Add or remove the platform's hooks in Claude Code's settings.json.

usage: settings_hooks.py SETTINGS HOOKS_DIR STOP(0|1) UPDATE(0|1)
Only entries that point into HOOKS_DIR are touched.
"""
import json
import os
import shlex
import shutil
import sys


def main(settings, hooks_dir, stop, update):
    path = os.path.realpath(settings)  # write through a symlinked settings.json
    exists = os.path.exists(path)
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.loads(handle.read() or "{}")
    except FileNotFoundError:
        data = {}
    hooks = data.get("hooks", {})
    before = json.dumps(data, sort_keys=True)
    mistakes = ("python3 -I", "mistakes.py", stop == "1")
    wanted = [
        ("Stop", "python3 -I", "learn_on_stop.py", stop == "1", {}, {}),
        ("SessionStart", "bash", "auto_update.sh", update == "1", {}, {}),
        ("SessionStart",) + mistakes + ({}, {"timeout": 5}),
        ("PreToolUse",) + mistakes + ({"matcher": "Bash|Edit|Write|NotebookEdit"}, {"timeout": 5}),
    ]
    for event, runner, script, enabled, group_keys, hook_keys in wanted:
        target = os.path.join(hooks_dir, script)
        # a missing script must not fail: python3 exits 2 then, which blocks a Stop hook
        quoted = shlex.quote(target)
        command = "[ -f %s ] && %s %s || true" % (quoted, runner, quoted)
        groups, present = [], False
        for group in hooks.get(event, []):
            kept = []
            for hook in group.get("hooks", []):
                if hook.get("command") == command:
                    if not enabled or present:
                        continue
                    present = True  # kept as is, with the user's timeout etc.
                kept.append(hook)
            if kept or not group.get("hooks"):
                groups.append(dict(group, hooks=kept))
        if enabled and not present:
            hook = dict({"type": "command", "command": command}, **hook_keys)
            groups.append(dict(group_keys, hooks=[hook]))
        if groups:
            hooks[event] = groups
        else:
            hooks.pop(event, None)
    if hooks:
        data["hooks"] = hooks
    else:
        data.pop("hooks", None)
    if json.dumps(data, sort_keys=True) == before:
        return
    if exists and not os.path.exists(path + ".clp-backup"):
        shutil.copy2(path, path + ".clp-backup")
    tmp = path + ".clp-tmp"
    # 0600 from the start: settings may hold secrets in "env"
    with os.fdopen(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as handle:
        json.dump(data, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    if exists:
        shutil.copymode(path, tmp)
    os.replace(tmp, path)
    print("  ~ %s (hooks updated)" % settings)


if __name__ == "__main__":
    try:
        main(*sys.argv[1:5])
    except (ValueError, AttributeError, TypeError) as error:
        sys.exit("warning: %s not changed, it is not valid settings JSON: %s" % (sys.argv[1], error))

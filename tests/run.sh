#!/usr/bin/env bash
# Smoke tests: install into a throw-away HOME, init fixture projects, check, uninstall.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
export CLAUDE_HOME="$HOME/.claude"
export CLP_BIN_DIR="$HOME/bin"
unset CLP_HUB CLP_MANIFEST CLP_HOME CLP_REF CLP_REPO CLP_NO_PULL || true
mkdir -p "$HOME"

pass=0; fail=0
ok()  { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL %s\n' "$1"; }
assert() { # description command...
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}
refute() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$d"; else ok "$d"; fi; }
CLP="$CLP_BIN_DIR/clp"
export CLP_NO_PULL=1

echo "== install"
bash "$ROOT/install.sh" >"$TMP/install.log" 2>&1 || { cat "$TMP/install.log"; exit 1; }
assert "clp linked" test -x "$CLP"
for a in orchestrator architect developer reviewer learning-analyst; do assert "agent $a" test -f "$CLAUDE_HOME/agents/$a.md"; done
for s in project-onboard learn retrospective knowledge-review cross-project-synthesis agent-evaluation token-review; do assert "skill $s" test -f "$CLAUDE_HOME/skills/$s/SKILL.md"; done
assert "global block" grep -q 'CLAUDE-SELF-LEARNING-PLATFORM:BEGIN' "$CLAUDE_HOME/CLAUDE.md"
assert "doctor passes (claude binary may be absent)" bash -c "'$CLP' doctor | grep -v \"'claude' not on PATH\" | grep -q 'agent orchestrator'"

echo "== idempotent install keeps user edits"
echo "my own rule" >> "$CLAUDE_HOME/CLAUDE.md"
echo "# local edit" >> "$CLAUDE_HOME/agents/reviewer.md"
bash "$ROOT/install.sh" >"$TMP/install2.log" 2>&1
assert "CLAUDE.md user content kept" grep -q 'my own rule' "$CLAUDE_HOME/CLAUDE.md"
assert "block not duplicated" test "$(grep -c 'CLAUDE-SELF-LEARNING-PLATFORM:BEGIN' "$CLAUDE_HOME/CLAUDE.md")" -eq 1
assert "edited agent kept" grep -q '# local edit' "$CLAUDE_HOME/agents/reviewer.md"
assert "new version offered as .clp-new" test -f "$CLAUDE_HOME/agents/reviewer.md.clp-new"
rm -f "$CLAUDE_HOME/agents/reviewer.md.clp-new"

echo "== hooks: registration"
S="$CLAUDE_HOME/settings.json"
# count settings.json hook commands for an event that contain a string
hooks_n() { python3 -I -c 'import json,sys
d=json.load(open(sys.argv[1]))
print(sum(sys.argv[3] in h["command"] for g in d.get("hooks",{}).get(sys.argv[2],[]) for h in g["hooks"]))' "$S" "$1" "$2"; }
assert "stop hook registered once" test "$(hooks_n Stop learn_on_stop.py)" -eq 1
assert "update hook registered once" test "$(hooks_n SessionStart auto_update.sh)" -eq 1
printf '{"model":"x","hooks":{"Stop":[{"hooks":[{"type":"command","command":"my-own-hook"}]}]}}\n' > "$S"
bash "$ROOT/install.sh" >/dev/null 2>&1; bash "$ROOT/install.sh" >/dev/null 2>&1
assert "foreign hook kept" test "$(hooks_n Stop my-own-hook)" -eq 1
assert "no duplicate after re-runs" test "$(hooks_n Stop learn_on_stop.py)" -eq 1
assert "other settings kept" grep -q '"model": "x"' "$S"
cp "$S" "$TMP/settings.good"; printf '{broken' > "$S"
assert "install survives invalid settings.json" bash "$ROOT/install.sh"
assert "invalid settings.json left alone" test "$(cat "$S")" = "{broken"
cp "$TMP/settings.good" "$S"

echo "== hooks: opt-out is remembered"
bash "$ROOT/install.sh" --no-hooks --no-auto-update >/dev/null 2>&1
assert "--no-hooks removes stop hook" test "$(hooks_n Stop learn_on_stop.py)" -eq 0
bash "$ROOT/install.sh" >/dev/null 2>&1
assert "re-run keeps --no-hooks" test "$(hooks_n Stop learn_on_stop.py)" -eq 0
assert "re-run keeps --no-auto-update" test "$(hooks_n SessionStart auto_update.sh)" -eq 0
bash "$ROOT/install.sh" --hooks --auto-update >/dev/null 2>&1
assert "--hooks restores" test "$(hooks_n Stop learn_on_stop.py)" -eq 1
assert "--auto-update restores" test "$(hooks_n SessionStart auto_update.sh)" -eq 1

echo "== hooks: /learn on stop"
HK="$CLAUDE_HOME/learning-hub/hooks/learn_on_stop.py"
W="$TMP/w/proj"; mkdir -p "$W/.agent" "$W/sub" "$TMP/w/plain"
edit_line() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"%s","input":{"file_path":"%s"}}]}}\n' "$1" "$2"; }
{ edit_line Edit "$W/a.txt"; edit_line Edit "$W/b.txt"; } > "$TMP/edit.jsonl"
edit_line Edit "$W/a.txt" > "$TMP/one.jsonl"
{ edit_line Edit "$W/a.txt"; edit_line Edit "$W/a.txt"; edit_line Edit "$W/a.txt"; } > "$TMP/three.jsonl"
{ cat "$TMP/one.jsonl"; printf '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t","is_error":true,"content":"tests failed"}]}}\n'; } > "$TMP/failed.jsonl"
edit_line Read "$W/a.txt" > "$TMP/read.jsonl"
edit_line Write "$TMP/elsewhere.txt" > "$TMP/outside.jsonl"
{ cat "$TMP/edit.jsonl"; printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"learn"}}]}}\n'; } > "$TMP/done.jsonl"
{ cat "$TMP/edit.jsonl"; printf '{"type":"user","message":{"content":"<command-name>/learn</command-name>"}}\n'; } > "$TMP/typed.jsonl"
stop() { # session cwd transcript [stop_hook_active]
  printf '{"session_id":"%s","cwd":"%s","transcript_path":"%s","stop_hook_active":%s}' "$1" "$2" "$3" "${4:-false}" | python3 -I "$HK"; }
assert "blocks after an edit" bash -c '[[ "$1" == *\"block\"*learn* ]]' _ "$(stop s1 "$W" "$TMP/edit.jsonl")"
assert "only once per session" test -z "$(stop s1 "$W" "$TMP/edit.jsonl")"
assert "silent after one small edit" test -z "$(stop t1 "$W" "$TMP/one.jsonl")"
assert "blocks after repeated edits" test -n "$(stop t2 "$W" "$TMP/three.jsonl")"
assert "blocks after an edit plus a failure" test -n "$(stop t3 "$W" "$TMP/failed.jsonl")"
assert "finds .agent from a subdirectory" test -n "$(stop s2 "$W/sub" "$TMP/edit.jsonl")"
assert "silent without edits" test -z "$(stop s3 "$W" "$TMP/read.jsonl")"
assert "silent for edits outside the project" test -z "$(stop s4 "$W" "$TMP/outside.jsonl")"
assert "silent without .agent" test -z "$(stop s5 "$TMP/w/plain" "$TMP/edit.jsonl")"
assert "silent when /learn ran as skill" test -z "$(stop s6 "$W" "$TMP/done.jsonl")"
assert "silent when /learn was typed" test -z "$(stop s7 "$W" "$TMP/typed.jsonl")"
assert "silent inside a stop-hook loop" test -z "$(stop s8 "$W" "$TMP/edit.jsonl" true)"
assert "bad input is not an error" bash -c 'echo nonsense | python3 -I "$1"' _ "$HK"

echo "== hooks: remembered mistakes"
MH="$CLAUDE_HOME/learning-hub/hooks/mistakes.py"
M="$TMP/m/proj"; mkdir -p "$M/.agent/knowledge" "$M/sub" "$TMP/m/plain"
cat > "$M/.agent/knowledge/mistakes.md" <<'EOT'
# Mistakes

```
## M-9999 - example inside a code block
- guard: ls
```

## M-0001 - Tests run with the wrong runner
- status: confirmed
- why: use tests/run.sh
- guard: \bpytest\b

## M-0002 - Rejected idea
- status: rejected
- guard: make

## M-0003 - Broken pattern
- status: observation
- guard: (

## M-0004 - Generated file edited by hand
- status: observation
- guard: /gen/
EOT
ss() { printf '{"hook_event_name":"SessionStart","session_id":"%s","cwd":"%s"}' "$1" "$2" | python3 -I "$MH"; }
pre() { # session cwd tool key value [agent]
  printf '{"hook_event_name":"PreToolUse","session_id":"%s","cwd":"%s","tool_name":"%s","tool_input":{"%s":"%s"},"agent_id":"%s"}' "$1" "$2" "$3" "$4" "$5" "${6:-}" | python3 -I "$MH"; }
ss m1 "$M" > "$TMP/ss.txt"
assert "session start lists mistakes" grep -q 'M-0001 Tests run with the wrong runner' "$TMP/ss.txt"
assert "session start lists unguarded status observation" grep -q 'M-0004' "$TMP/ss.txt"
refute "session start omits rejected" grep -q 'M-0002' "$TMP/ss.txt"
refute "session start omits code-block examples" grep -q 'M-9999' "$TMP/ss.txt"
assert "session start silent without .agent" test -z "$(ss m1 "$TMP/m/plain")"
pre m1 "$M/sub" Bash command "pytest -q" > "$TMP/pre.txt"
assert "guard denies a matching command" grep -q '"permissionDecision": "deny"' "$TMP/pre.txt"
assert "guard explains why" grep -q 'use tests/run.sh' "$TMP/pre.txt"
assert "retry is allowed" test -z "$(pre m1 "$M" Bash command "pytest -q")"
assert "another agent is warned too" test -n "$(pre m1 "$M" Bash command "pytest -q" a2)"
assert "guard matches edited paths" test -n "$(pre m2 "$M" Edit file_path "$M/gen/x.py")"
assert "silent without a match" test -z "$(pre m3 "$M" Bash command "ls")"
assert "rejected guard ignored" test -z "$(pre m4 "$M" Bash command "make")"
assert "bad hook input is not an error" bash -c 'echo nonsense | python3 -I "$1"' _ "$MH"
assert "mistake hooks registered once" test "$(hooks_n SessionStart mistakes.py)$(hooks_n PreToolUse mistakes.py)" = "11"
assert "guard only on tools it can match" grep -q '"matcher": "Bash|Edit|Write|NotebookEdit"' "$S"
bash "$ROOT/install.sh" --no-hooks >/dev/null 2>&1
assert "--no-hooks removes mistake hooks" test "$(hooks_n SessionStart mistakes.py)$(hooks_n PreToolUse mistakes.py)" = "00"
bash "$ROOT/install.sh" --hooks >/dev/null 2>&1

echo "== hooks: /learn after repeated failures"
fail_line() { printf '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t","is_error":true,"content":"x"}]}}\n'; }
{ fail_line; fail_line; fail_line; } > "$TMP/fails.jsonl"
{ fail_line; fail_line; } > "$TMP/fails2.jsonl"
assert "asks after three failures without edits" test -n "$(stop f1 "$W" "$TMP/fails.jsonl")"
assert "silent after two failures" test -z "$(stop f2 "$W" "$TMP/fails2.jsonl")"

echo "== usage analysis"
U="$TMP/usage/.claude"; mkdir -p "$U/projects/-w-secretproj/s1/subagents" "$U/learning-hub"
printf '{"enabledPlugins":{"busy@m":true,"idle@m":true,"off@m":false}}' > "$U/settings.json"
python3 -I - "$U/projects/-w-secretproj" <<'EOT'
import json, sys, datetime
d = sys.argv[1]
now = datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00", "Z")
def e(kind, content, ts=now, mid=None, usage=None, **extra):
    m = {"role": kind, "content": content}
    if mid: m["id"] = mid
    if usage: m["usage"] = dict(zip(("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens"), usage))
    return json.dumps(dict(type=kind, timestamp=ts, cwd="/w/secretproj", message=m, **extra))
use = lambda i, n, a: {"type": "tool_use", "id": i, "name": n, "input": a}
main = [
    e("assistant", [use("a", "Bash", {})], mid="m1", usage=(10, 60000, 0, 100)),
    e("assistant", [use("b", "mcp__secrethost__run", {})], mid="m1", usage=(10, 60000, 0, 100)),  # same message, second block
    e("user", [{"type": "tool_result", "tool_use_id": "a", "content": "x" * 90000}]),
    e("assistant", [use("c", "Skill", {"skill": "busy:thing"})], mid="m2", usage=(10, 0, 200000, 100)),
    e("user", [{"type": "text", "text": "Base directory for this skill: /h/skills/thing\n" + "y" * 5000}], isMeta=True),
    json.dumps({"type": "api-request-blob", "message": {"content": [{"type": "text", "text": "Base directory for this skill: /h/skills/thing\n"}]}}),
    e("assistant", [], ts="2000-01-01T00:00:00Z", mid="old", usage=(999999, 0, 0, 0)),
    "not json",
]
open(d + "/s1.jsonl", "w").write("\n".join(main))
img = {"type": "image", "source": {"type": "base64", "data": "A" * 400000}}
open(d + "/s3.jsonl", "w").write("\n".join([
    e("assistant", [use("r", "Read", {})], mid="h1", usage=(1, 100, 0, 0), entrypoint="sdk-ts"),
    e("user", [{"type": "tool_result", "tool_use_id": "r", "content": [img, {"type": "text", "text": "z" * 10}]}])]))
open(d + "/s2.jsonl", "w").write(main[0])  # resumed session copies history
open(d + "/s1/subagents/agent-1.jsonl", "w").write(e("assistant", [], mid="s", usage=(5, 0, 1000, 7)))
EOT
usage() { HOME="$TMP/usage" CLAUDE_HOME="$U" "$CLP" usage "$@"; }
usage > "$TMP/usage.txt" 2>&1
assert "counts each message once" grep -Eq 'calls +4$' "$TMP/usage.txt"
assert "sums output tokens" grep -Eq 'output +207$' "$TMP/usage.txt"
assert "lists projects on screen" grep -q '/w/secretproj' "$TMP/usage.txt"
assert "ranks tool results" grep -Eq 'Bash +90[0-9]{3}' "$TMP/usage.txt"
assert "counts a skill load once" grep -Eq 'thing +1x' "$TMP/usage.txt"
assert "names the unused plugin" grep -q 'idle@m' "$TMP/usage.txt"
refute "used plugin not reported unused" grep -q 'busy@m' "$TMP/usage.txt"
refute "disabled plugin not reported" grep -q 'off@m' "$TMP/usage.txt"
assert "images are not counted as characters" grep -Eq 'Read +10$' "$TMP/usage.txt"
assert "images counted separately" grep -Eq 'images +1$' "$TMP/usage.txt"
assert "start context ignores automated sessions" grep -Eq 'start context +60010$' "$TMP/usage.txt"
assert "automated sessions shown" grep -Eq 'automated +1 sessions, 101 tokens' "$TMP/usage.txt"
refute "no proposal without --propose" bash -c "ls '$U'/learning-hub/proposals/usage-*"
usage --propose >/dev/null 2>&1
PR="$(ls "$U"/learning-hub/proposals/usage-*.md)"
assert "proposal written for approval" grep -q 'status: proposed' "$PR"
assert "proposal gives evidence" grep -q 'evidence:' "$PR"
refute "proposal holds no project, host or plugin names" grep -Eq 'secretproj|secrethost|idle' "$PR"
assert "settings untouched" grep -q '"idle@m":true' "$U/settings.json"
refute "bad --days rejected" usage --days nope

echo "== update: re-run and auto-update"
G() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }
SRC="$TMP/src"; mkdir -p "$SRC"; (cd "$ROOT" && tar -cf - --exclude=.git .) | (cd "$SRC" && tar -xf -)
G -C "$SRC" init -q; G -C "$SRC" add -A; G -C "$SRC" commit -qm one
G clone -q "$SRC" "$TMP/clone"
release() { echo "$1" > "$SRC/VERSION"; G -C "$SRC" commit -qam "$1"; }
H2="$TMP/home2"
in2() { HOME="$H2" CLAUDE_HOME="$H2/.claude" CLP_BIN_DIR="$H2/bin" CLP_NO_PULL="${NOPULL:-}" "$@"; }
in2 bash "$TMP/clone/install.sh" >/dev/null 2>&1
release 9.0.1
in2 bash "$TMP/clone/install.sh" >"$TMP/up.log" 2>&1
assert "re-run pulls the new version" grep -q '9.0.1' "$TMP/clone/VERSION"
assert "re-run installs the new version" grep -q 'Platform 9.0.1' "$TMP/up.log"
release 9.0.2
echo dirty >> "$TMP/clone/README.md"
in2 bash "$TMP/clone/install.sh" >/dev/null 2>&1
assert "local changes block the pull" grep -q '9.0.1' "$TMP/clone/VERSION"
G -C "$TMP/clone" checkout -q README.md
auto="$H2/.claude/learning-hub/hooks/auto_update.sh"
in2 bash "$auto" --run >/dev/null 2>&1
assert "auto-update applies the new version" grep -q '9.0.2' "$TMP/clone/VERSION"
release 9.0.3
in2 bash "$auto" --run >/dev/null 2>&1
assert "auto-update is rate limited" grep -q '9.0.2' "$TMP/clone/VERSION"
in2 env CLP_UPDATE_INTERVAL=0 bash "$auto" --run >/dev/null 2>&1
assert "auto-update runs again after the interval" grep -q '9.0.3' "$TMP/clone/VERSION"
G -C "$TMP/clone" checkout -q --detach
release 9.0.4
in2 env CLP_UPDATE_INTERVAL=0 bash "$auto" --run >/dev/null 2>&1
assert "pinned (detached) checkout is not moved" grep -q '9.0.3' "$TMP/clone/VERSION"
assert "session-start hook returns silently" test -z "$(in2 bash "$auto" 2>&1)"

echo "== update: one-line installer re-run"
H3="$TMP/home3"; GC="$TMP/gitconfig"
printf '[url "file://%s"]\n\tinsteadOf = https://github.com/t/clp.git\n' "$SRC" > "$GC"
piped() { HOME="$H3" CLAUDE_HOME="$H3/.claude" CLP_BIN_DIR="$H3/bin" CLP_HOME="$H3/clp" CLP_REPO=t/clp \
  CLP_NO_PULL="" GIT_CONFIG_GLOBAL="$GC" bash < "$SRC/install.sh"; }
piped >/dev/null 2>&1; release 9.0.5; piped >/dev/null 2>&1
assert "second run updates the clone" grep -q '9.0.5' "$H3/clp/VERSION"
assert "clone stays on its branch" test "$(git -C "$H3/clp" symbolic-ref --short HEAD)" = "main"
release 9.0.6; piped >/dev/null 2>&1
assert "third run updates too" grep -q '9.0.6' "$H3/clp/VERSION"

echo "== update: safety"
cl="$TMP/clone"; again() { in2 env CLP_UPDATE_INTERVAL=0 bash "$auto" --run >"$TMP/auto.log" 2>&1; }
G -C "$cl" checkout -q main; again
agent="$H2/.claude/agents/reviewer.md"
echo "UNFINISHED" >> "$cl/core/agents/reviewer.md"; G -C "$cl" commit -qam wip-local; again
refute "unpushed commit is not installed" grep -q UNFINISHED "$agent"
G -C "$cl" reset -q --hard '@{u}'
G -C "$cl" checkout -q -b wip -t origin/main; echo "UNFINISHED" >> "$cl/core/agents/reviewer.md"; again
refute "dirty work on another branch is not installed" grep -q UNFINISHED "$agent"
G -C "$cl" checkout -q core/agents/reviewer.md
echo UNFINISHED > "$cl/core/agents/draft.md"; G -C "$cl" checkout -q main; release 9.0.7; again
assert "untracked draft is not installed" test ! -e "$H2/.claude/agents/draft.md"
rm "$cl/core/agents/draft.md"
echo '# changed by release' >> "$SRC/core/hooks/auto_update.sh"; sed -i.bak '2i\
# a release that shifts every byte offset of the running updater' "$SRC/core/hooks/auto_update.sh"; rm "$SRC/core/hooks/auto_update.sh.bak"
G -C "$SRC" commit -qam updater
assert "updater survives replacing itself" again
refute "no shell errors in the updater log" grep -qi 'error' "$TMP/auto.log"

S3="$H3/.claude/settings.json"
( cd "$H3/clp" && echo mine > mine.txt && G add mine.txt && G commit -qm mine )
release 9.0.8; piped >"$TMP/piped.log" 2>&1
assert "installer keeps local commits" test -f "$H3/clp/mine.txt"
assert "installer says why it did not update" grep -qi 'not updated' "$TMP/piped.log"

H4="$TMP/home4"; G -C "$SRC" tag v1
tagged() { HOME="$H4" CLAUDE_HOME="$H4/.claude" CLP_BIN_DIR="$H4/bin" CLP_HOME="$H4/clp" CLP_REPO=t/clp \
  CLP_REF="$1" CLP_NO_PULL="" GIT_CONFIG_GLOBAL="$GC" bash < "$SRC/install.sh"; }
tagged v1 >/dev/null 2>&1; tagged main >/dev/null 2>&1
assert "switching from a tag to a branch keeps updates working" git -C "$H4/clp" rev-parse --verify -q '@{u}'

echo "== update: pinning, hidden files, detached commits"
G -C "$cl" checkout -q main; G -C "$cl" reset -q --hard '@{u}'; again
G -C "$cl" config status.showUntrackedFiles no
echo "info/exclude" > /dev/null; echo '*.swp' >> "$cl/.git/info/exclude"
mkdir -p "$cl/core/skills/draft"; echo UNFINISHED > "$cl/core/skills/draft/SKILL.md"; release 9.1.0; again
assert "untracked file hidden by git config is not installed" test ! -e "$H2/.claude/skills/draft"
rm -r "$cl/core/skills/draft"; echo swap > "$cl/core/agents/x.swp"; release 9.1.1; again
assert "ignored file is not installed" test ! -e "$H2/.claude/agents/x.swp"
rm "$cl/core/agents/x.swp"; touch "$cl/core/agents/.DS_Store"; echo .DS_Store >> "$cl/.git/info/exclude"; again
assert ".DS_Store does not block the update" grep -q "$(git -C "$cl" rev-parse HEAD)" "$H2/.claude/learning-hub/.installed-rev"

# a release from before 1.1.0: its library lacks the new helpers, its installer rejects new flags
G -C "$SRC" checkout -q -b old
printf 'CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"\n' > "$SRC/lib/common.sh"
printf '#!/usr/bin/env bash\nfor a in "$@"; do case "$a" in --no-link|--no-claude-md) ;; *) exit 2 ;; esac; done\nmkdir -p "$HOME"; echo "$*" > "$HOME/old-installed"\n' > "$SRC/install.sh"
G -C "$SRC" commit -qam old; G -C "$SRC" tag v0.9; G -C "$SRC" checkout -q main
pin() { HOME="$TMP/home5" CLAUDE_HOME="$TMP/home5/.claude" CLP_BIN_DIR="$TMP/home5/bin" CLP_HOME="$TMP/home5/clp" CLP_REPO=t/clp \
  CLP_REF=v0.9 CLP_NO_PULL="" GIT_CONFIG_GLOBAL="$GC" bash -s -- "$@" < "$SRC/install.sh"; }
assert "pinning an older release installs it" pin --no-hooks --no-link
assert "older installer gets only flags it knows" grep -qx -- '--no-link' "$TMP/home5/old-installed"

G -C "$H3/clp" reset -q --hard origin/main; G -C "$H3/clp" checkout -q --detach
( cd "$H3/clp" && echo mine > detached.txt && G add detached.txt && G commit -qm detached-work )
lost="$(git -C "$H3/clp" rev-parse HEAD)"; release 9.1.2; piped >"$TMP/piped.log" 2>&1
assert "detached commit stays on a branch" bash -c "git -C '$H3/clp' branch --contains $lost | grep -q clp-backup"
assert "installer names the backup branch" grep -q 'clp-backup' "$TMP/piped.log"

release 9.1.3
piped_nopull() { HOME="$H3" CLAUDE_HOME="$H3/.claude" CLP_BIN_DIR="$H3/bin" CLP_HOME="$H3/clp" CLP_REPO=t/clp \
  CLP_NO_PULL="" GIT_CONFIG_GLOBAL="$GC" bash -s -- --no-pull < "$SRC/install.sh"; }
piped_nopull >/dev/null 2>&1
assert "--no-pull works for the one-line installer" grep -q '9.1.2' "$H3/clp/VERSION"

echo "== hooks: robustness"
cmd_for() { python3 -I -c 'import json,sys
d=json.load(open(sys.argv[1]))
print(next(h["command"] for g in d["hooks"][sys.argv[2]] for h in g["hooks"] if sys.argv[3] in h["command"]))' "$@"; }
for pair in "Stop learn_on_stop.py" "SessionStart auto_update.sh"; do
  c="$(cmd_for "$S3" $pair)"; c="${c//learning-hub/gone}"
  assert "missing ${pair#* } does not block the session" bash -c "$c" </dev/null
done
printf '{"env":{"A":"Zoë"}}' > "$S"; bash "$ROOT/install.sh" >/dev/null 2>&1
assert "non-ascii settings stay readable" grep -q 'Zoë' "$S"
sed -i.bak 's/"type": "command",/"type": "command", "timeout": 7,/' "$S"; rm "$S.bak"
bash "$ROOT/install.sh" >/dev/null 2>&1
assert "user timeout on our hook kept" grep -q '"timeout": 7' "$S"
mkdir -p "$TMP/sub/subagents"; cp "$TMP/read.jsonl" "$TMP/sub.jsonl"; cp "$TMP/edit.jsonl" "$TMP/sub/subagents/agent-1.jsonl"
assert "sees edits made by subagents" test -n "$(stop s9 "$W" "$TMP/sub.jsonl")"

echo "== stack detection"
mk() { mkdir -p "$TMP/p/$1"; }
mk rust;   printf '[package]\nname="x"\n' > "$TMP/p/rust/Cargo.toml"
mk kotlin; mkdir -p "$TMP/p/kotlin/src"; echo 'fun main() {}' > "$TMP/p/kotlin/src/Main.kt"
mk java;   echo '<project/>' > "$TMP/p/java/pom.xml"
mk ts;     echo '{}' > "$TMP/p/ts/tsconfig.json"; echo '{"dependencies":{}}' > "$TMP/p/ts/package.json"
mk react;  echo '{"dependencies":{"react": "^19.0.0"}}' > "$TMP/p/react/package.json"; echo '{}' > "$TMP/p/react/tsconfig.json"
mk py;     echo '[project]' > "$TMP/p/py/pyproject.toml"
mk poly;   echo '[package]' > "$TMP/p/poly/Cargo.toml"; echo '[project]' > "$TMP/p/poly/pyproject.toml"
mk empty
mk vendored; mkdir -p "$TMP/p/vendored/node_modules/x"; echo '[package]' > "$TMP/p/vendored/node_modules/x/Cargo.toml"
det() { "$CLP" detect "$TMP/p/$1" | paste -sd, -; }
[ "$(det rust)" = "rust" ] && ok "rust" || bad "rust ($(det rust))"
[ "$(det kotlin)" = "kotlin" ] && ok "kotlin" || bad "kotlin ($(det kotlin))"
[ "$(det java)" = "java" ] && ok "java" || bad "java ($(det java))"
[ "$(det ts)" = "typescript" ] && ok "typescript (no react)" || bad "typescript ($(det ts))"
[ "$(det react)" = "react,typescript" ] && ok "react + typescript" || bad "react ($(det react))"
[ "$(det py)" = "python" ] && ok "python" || bad "python ($(det py))"
[ "$(det poly)" = "python,rust" ] && ok "polyglot" || bad "polyglot ($(det poly))"
[ -z "$(det empty)" ] && ok "empty detects nothing" || bad "empty"
[ -z "$(det vendored)" ] && ok "vendored dirs ignored" || bad "vendored ($(det vendored))"

echo "== init"
"$CLP" init "$TMP/p/rust" >/dev/null
P="$TMP/p/rust"
assert ".agent/project.yml" grep -q '^stack: rust' "$P/.agent/project.yml"
assert "knowledge files" test -f "$P/.agent/knowledge/decisions.md"
assert "project CLAUDE.md block" grep -q 'cargo test' "$P/CLAUDE.md"
assert "no backup file in repo" test ! -e "$P/CLAUDE.md.clp-backup"
echo "my project note" >> "$P/.agent/knowledge/preferences.md"
"$CLP" init "$P" >/dev/null
assert "re-init keeps edits" grep -q 'my project note' "$P/.agent/knowledge/preferences.md"
assert "registered once" test "$(grep -c "^rust	" "$HOME/.claude/learning-hub/registry/projects.tsv")" -eq 1
"$CLP" init "$TMP/p/react" --id web-app >/dev/null
assert "custom id" grep -q '^id: web-app' "$TMP/p/react/.agent/project.yml"
refute "invalid id rejected" "$CLP" init "$TMP/p/py" --id "Bad_ID"
refute "unknown stack rejected" "$CLP" init "$TMP/p/py" --stack cobol
assert "list shows projects" bash -c "'$CLP' list | grep -q web-app"
assert "status runs" "$CLP" status "$P"

echo "== check"
assert "fresh project passes" "$CLP" check "$P"
cat >> "$P/.agent/knowledge/patterns.md" <<'EOT'

## P-0001 - Valid entry
- status: confirmed
- date: 2026-12-13
- scope: project
- confidence: high
- evidence: cargo test output
EOT
assert "valid entry passes" "$CLP" check "$P"
cat >> "$P/.agent/knowledge/patterns.md" <<'EOT'

## P-0002 - Missing evidence
- status: confirmed
- date: 2026-12-13
- scope: project
- confidence: high
EOT
refute "missing field detected" "$CLP" check "$P"
cat > "$P/.agent/knowledge/patterns.md" <<'EOT'
## P-0003 - Generic without approval
- status: confirmed
- date: 2026-12-13
- scope: generic
- confidence: high
- evidence: something
EOT
refute "generic confirmed needs approval" "$CLP" check "$P"
printf '## P-0004 - Leaky\n- status: observation\n- date: 2026-12-13\n- scope: project\n- confidence: low\n- evidence: token: ghp_abcdefghijklmnopqrstuvwxyz0123456789\n' > "$P/.agent/knowledge/patterns.md"
refute "secret detected" "$CLP" check "$P"
printf '# Patterns\n' > "$P/.agent/knowledge/patterns.md"
entry='## M-0001 - Guarded\n- status: observation\n- date: 2026-12-13\n- scope: project\n- confidence: low\n- evidence: x\n- guard: %s\n'
printf "$entry" 'cargo (nightly' > "$P/.agent/knowledge/mistakes.md"
refute "invalid guard regex detected" "$CLP" check "$P"
printf "$entry" 'cargo [+]nightly' > "$P/.agent/knowledge/mistakes.md"
assert "valid guard passes" "$CLP" check "$P"
assert "check leaves the checkout clean" test ! -e "$ROOT/core/hooks/__pycache__"

echo "== hub privacy"
H="$HOME/.claude/learning-hub/shared-patterns"
assert "empty hub passes" "$CLP" check-hub
printf '## G-0001 - Generic\n- status: observation\n- date: 2026-12-13\n- confidence: low\n- evidence: abstract\n' > "$H/ok.md"
assert "clean pattern passes" "$CLP" check-hub
printf '## G-0002 - Leak\n- status: observation\n- date: 2026-12-13\n- confidence: low\n- evidence: seen in %s/src\n' "$P" > "$H/leak.md"
refute "project path leak detected" "$CLP" check-hub
rm "$H/leak.md"
printf '## G-0003 - Unconfirmed claim\n- status: confirmed\n- date: 2026-12-13\n- confidence: high\n- independent_projects: 1\n- evidence: abstract\n' > "$H/conf.md"
refute "confirmed needs 2 projects or approval" "$CLP" check-hub
rm "$H/conf.md"

echo "== custom stack"
"$CLP" new-stack go >/dev/null
sed -i.bak 's/^detect: .*/detect: go.mod/' "$HOME/.claude/learning-hub/stacks.d/go/stack.yml"
mk gosvc; echo 'module x' > "$TMP/p/gosvc/go.mod"
[ "$(det gosvc)" = "go" ] && ok "custom stack detected" || bad "custom stack ($(det gosvc))"
assert "stacks lists custom" bash -c "'$CLP' stacks | grep -q '(custom)'"
bash "$ROOT/install.sh" >/dev/null 2>&1
assert "custom stack survives update" test -f "$HOME/.claude/learning-hub/stacks.d/go/stack.yml"

echo "== uninstall"
printf '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"my-own-hook"}]}]}}\n' > "$S"; bash "$ROOT/install.sh" >/dev/null 2>&1
bash "$ROOT/uninstall.sh" >"$TMP/un.log" 2>&1
assert "agents removed" test ! -f "$CLAUDE_HOME/agents/orchestrator.md"
assert "modified agent kept" test -f "$CLAUDE_HOME/agents/reviewer.md"
assert "block removed" bash -c "! grep -q 'CLAUDE-SELF-LEARNING-PLATFORM:BEGIN' '$CLAUDE_HOME/CLAUDE.md'"
assert "user CLAUDE.md content kept" grep -q 'my own rule' "$CLAUDE_HOME/CLAUDE.md"
assert "clp link removed" test ! -e "$CLP"
assert "mistake hooks removed" test "$(hooks_n SessionStart mistakes.py)$(hooks_n PreToolUse mistakes.py)" = "00"
assert "hooks removed from settings" test "$(hooks_n Stop learn_on_stop.py)$(hooks_n SessionStart auto_update.sh)" = "00"
assert "hook scripts removed" test ! -e "$HK"
assert "foreign hook survives uninstall" test "$(hooks_n Stop my-own-hook)" -eq 1
assert "knowledge kept" test -d "$HOME/.claude/learning-hub"
assert "project .agent untouched" test -f "$P/.agent/project.yml"

echo
echo "passed: $pass  failed: $fail"
[ "$fail" -eq 0 ]

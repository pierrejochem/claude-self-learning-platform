#!/usr/bin/env bash
# Smoke tests: install into a throw-away HOME, init fixture projects, check, uninstall.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
export CLAUDE_HOME="$HOME/.claude"
export CLP_BIN_DIR="$HOME/bin"
unset CLP_HUB CLP_MANIFEST || true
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

echo "== install"
bash "$ROOT/install.sh" >"$TMP/install.log" 2>&1 || { cat "$TMP/install.log"; exit 1; }
assert "clp linked" test -x "$CLP"
for a in orchestrator architect developer reviewer learning-analyst; do assert "agent $a" test -f "$CLAUDE_HOME/agents/$a.md"; done
for s in project-onboard learn retrospective knowledge-review cross-project-synthesis agent-evaluation; do assert "skill $s" test -f "$CLAUDE_HOME/skills/$s/SKILL.md"; done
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
bash "$ROOT/uninstall.sh" >"$TMP/un.log" 2>&1
assert "agents removed" test ! -f "$CLAUDE_HOME/agents/orchestrator.md"
assert "modified agent kept" test -f "$CLAUDE_HOME/agents/reviewer.md"
assert "block removed" bash -c "! grep -q 'CLAUDE-SELF-LEARNING-PLATFORM:BEGIN' '$CLAUDE_HOME/CLAUDE.md'"
assert "user CLAUDE.md content kept" grep -q 'my own rule' "$CLAUDE_HOME/CLAUDE.md"
assert "clp link removed" test ! -e "$CLP"
assert "knowledge kept" test -d "$HOME/.claude/learning-hub"
assert "project .agent untouched" test -f "$P/.agent/project.yml"

echo
echo "passed: $pass  failed: $fail"
[ "$fail" -eq 0 ]

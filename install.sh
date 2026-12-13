#!/usr/bin/env bash
# Claude Self-Learning Platform -- installer
#
# One-liner (replace OWNER if you forked the repo):
#   curl -fsSL https://raw.githubusercontent.com/OWNER/claude-self-learning-platform/main/install.sh | bash
#
# Options (pass after `bash -s --` when piping):
#   --no-link         do not create the `clp` command in ~/.local/bin
#   --no-claude-md    do not touch ~/.claude/CLAUDE.md
#
# Environment:
#   CLP_REPO   GitHub repo to install from      (default: pierrejochem/claude-self-learning-platform)
#   CLP_REF    branch or tag                    (default: main)
#   CLP_HOME   where the platform is cloned     (default: ~/.local/share/claude-self-learning-platform)
#   CLP_BIN_DIR  where `clp` is linked          (default: ~/.local/bin)
#   CLAUDE_HOME  Claude Code config directory   (default: ~/.claude)
set -euo pipefail

CLP_REPO="${CLP_REPO:-pierrejochem/claude-self-learning-platform}"
CLP_REF="${CLP_REF:-main}"
CLP_HOME="${CLP_HOME:-$HOME/.local/share/claude-self-learning-platform}"
CLP_BIN_DIR="${CLP_BIN_DIR:-$HOME/.local/bin}"

LINK=1
TOUCH_CLAUDE_MD=1
for arg in "$@"; do
  case "$arg" in
    --no-link) LINK=0 ;;
    --no-claude-md) TOUCH_CLAUDE_MD=0 ;;
    -h|--help) sed -n '2,17p' "${BASH_SOURCE[0]:-/dev/null}" 2>/dev/null | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

# --- 1. locate or fetch the platform sources ---------------------------------
SELF="${BASH_SOURCE[0]:-}"
ROOT=""
if [ -n "$SELF" ] && [ -f "$SELF" ]; then
  cand="$(cd "$(dirname "$SELF")" && pwd)"
  if [ -d "$cand/core" ] && [ -f "$cand/lib/common.sh" ]; then ROOT="$cand"; fi
fi

if [ -z "$ROOT" ]; then
  echo "Fetching ${CLP_REPO}@${CLP_REF} ..."
  if command -v git >/dev/null 2>&1; then
    if [ -d "$CLP_HOME/.git" ]; then
      git -C "$CLP_HOME" fetch --quiet --depth 1 origin "$CLP_REF"
      git -C "$CLP_HOME" checkout --quiet FETCH_HEAD
    else
      mkdir -p "$(dirname "$CLP_HOME")"
      git clone --quiet --depth 1 --branch "$CLP_REF" "https://github.com/${CLP_REPO}.git" "$CLP_HOME"
    fi
  elif command -v curl >/dev/null 2>&1 && command -v tar >/dev/null 2>&1; then
    mkdir -p "$CLP_HOME"
    curl -fsSL "https://github.com/${CLP_REPO}/archive/${CLP_REF}.tar.gz" | tar -xz -C "$CLP_HOME" --strip-components=1
  else
    echo "error: need git, or curl and tar" >&2; exit 1
  fi
  ROOT="$CLP_HOME"
fi

# shellcheck source=lib/common.sh
. "$ROOT/lib/common.sh"
VERSION="$(cat "$ROOT/VERSION" 2>/dev/null || echo dev)"

echo "Installing Claude Self-Learning Platform ${VERSION}"
echo "  platform sources : $ROOT"
echo "  Claude config    : $CLAUDE_HOME"
echo

# --- 2. agents, skills, hub, stacks ------------------------------------------
mkdir -p "$CLAUDE_HOME/agents" "$CLAUDE_HOME/skills" "$CLP_HUB"
clp_install_tree "$ROOT/core/agents" "$CLAUDE_HOME/agents"
clp_install_tree "$ROOT/core/skills" "$CLAUDE_HOME/skills"
clp_install_tree "$ROOT/core/hub"    "$CLP_HUB"
# Stacks: managed copies live in stacks/, your own go to stacks.d/ (never touched).
for d in "$ROOT"/stacks/*/; do
  id="$(basename "$d")"
  [ "$id" = "_template" ] && continue
  clp_install_tree "$d" "$CLP_HUB/stacks/$id"
done
mkdir -p "$CLP_HUB/stacks.d" "$CLP_HUB/shared-patterns" "$CLP_HUB/proposals" "$CLP_HUB/evaluations" "$CLP_HUB/registry"
[ -f "$CLP_HUB/registry/projects.tsv" ] || printf 'id\tpath\tstacks\tinitialized\n' > "$CLP_HUB/registry/projects.tsv"
printf '%s\n' "$ROOT" > "$CLP_HUB/.platform-root"

# --- 3. global rules -----------------------------------------------------------
if [ "$TOUCH_CLAUDE_MD" -eq 1 ]; then
  clp_update_block "$CLAUDE_HOME/CLAUDE.md" "$ROOT/core/CLAUDE.learning.md"
fi

# --- 4. clp command -------------------------------------------------------------
if [ "$LINK" -eq 1 ]; then
  mkdir -p "$CLP_BIN_DIR"
  ln -sf "$ROOT/bin/clp" "$CLP_BIN_DIR/clp"
  chmod +x "$ROOT/bin/clp"
  echo "  + $CLP_BIN_DIR/clp"
  case ":$PATH:" in
    *":$CLP_BIN_DIR:"*) ;;
    *) echo; echo "Note: $CLP_BIN_DIR is not on your PATH. Add this to your shell profile:"
       echo "  export PATH=\"$CLP_BIN_DIR:\$PATH\"" ;;
  esac
fi

cat <<MSG

Done. Next steps:
  cd /path/to/your/project
  clp init            # detects the stack, creates .agent/ and registers the project
  claude              # then run /project-onboard

Check the setup any time with:  clp doctor
MSG

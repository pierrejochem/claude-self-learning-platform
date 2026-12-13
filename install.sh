#!/usr/bin/env bash
# Claude Self-Learning Platform -- installer
#
# One-liner (replace OWNER if you forked the repo):
#   curl -fsSL https://raw.githubusercontent.com/OWNER/claude-self-learning-platform/main/install.sh | bash
#
# Options (pass after `bash -s --` when piping):
#   --no-link         do not create the `clp` command in ~/.local/bin
#   --no-claude-md    do not touch ~/.claude/CLAUDE.md
#   --no-hooks        no /learn prompt and no mistake reminders
#   --no-auto-update  no daily background update
#   --no-pull         install the sources as they are (not remembered)
#   Choices are remembered; undo with --link, --claude-md, --hooks, --auto-update.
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
ARGS=("$@")
LINK=""
TOUCH_CLAUDE_MD=""
HOOKS=""
AUTO_UPDATE=""
for arg in "$@"; do
  case "$arg" in
    --link) LINK=1 ;;
    --no-link) LINK=0 ;;
    --claude-md) TOUCH_CLAUDE_MD=1 ;;
    --no-claude-md) TOUCH_CLAUDE_MD=0 ;;
    --hooks) HOOKS=1 ;;
    --no-hooks) HOOKS=0 ;;
    --auto-update) AUTO_UPDATE=1 ;;
    --no-auto-update) AUTO_UPDATE=0 ;;
    --no-pull) export CLP_NO_PULL=1 ;;
    -h|--help) sed -n '2,21p' "${BASH_SOURCE[0]:-/dev/null}" 2>/dev/null | sed 's/^# \{0,1\}//'; exit 0 ;;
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

FETCHED=0
if [ -z "$ROOT" ]; then
  FETCHED=1
  echo "Fetching ${CLP_REPO}@${CLP_REF} ..."
  if [ -n "${CLP_NO_PULL:-}" ] && [ -f "$CLP_HOME/install.sh" ]; then
    echo "  --no-pull: using the sources already in $CLP_HOME"
  elif command -v git >/dev/null 2>&1; then
    if [ -d "$CLP_HOME/.git" ]; then
      # no --depth here: the branch must stay fast-forwardable for the auto-updater
      if [ -f "$CLP_HOME/.git/shallow" ]; then git -C "$CLP_HOME" fetch --quiet --unshallow origin || true; fi
      # commits made on a detached HEAD would be lost by switching away
      if ! git -C "$CLP_HOME" symbolic-ref -q HEAD >/dev/null \
        && [ -z "$(git -C "$CLP_HOME" for-each-ref --contains HEAD)" ]; then
        backup="clp-backup-$(git -C "$CLP_HOME" rev-parse --short HEAD)"
        git -C "$CLP_HOME" branch "$backup"
        echo "warning: local commits kept on branch $backup in $CLP_HOME" >&2
      fi
      if git -C "$CLP_HOME" ls-remote --exit-code --heads origin "$CLP_REF" >/dev/null 2>&1; then
        # a tag or single-branch clone does not track this branch yet
        spec="+refs/heads/$CLP_REF:refs/remotes/origin/$CLP_REF"
        git -C "$CLP_HOME" config --get-all remote.origin.fetch | grep -Fxq -e "$spec" \
          || git -C "$CLP_HOME" config --add remote.origin.fetch "$spec"
        git -C "$CLP_HOME" fetch --quiet origin "$CLP_REF"
        # never force: local commits and changes stay where they are
        if git -C "$CLP_HOME" show-ref --verify --quiet "refs/heads/$CLP_REF"; then
          git -C "$CLP_HOME" checkout --quiet "$CLP_REF" \
            && git -C "$CLP_HOME" merge --quiet --ff-only "origin/$CLP_REF" \
            || echo "warning: $CLP_HOME not updated (local commits or changes); installing it as it is" >&2
        else
          git -C "$CLP_HOME" checkout --quiet -b "$CLP_REF" --track "origin/$CLP_REF"
        fi
      else
        git -C "$CLP_HOME" fetch --quiet origin "$CLP_REF"
        git -C "$CLP_HOME" checkout --quiet FETCH_HEAD   # tag: stays pinned
      fi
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

# A pinned release from before 1.1.0 has an older library: let its own installer run.
if ! declare -F clp_opt_get >/dev/null; then
  old_args=()
  for arg in ${ARGS[@]+"${ARGS[@]}"}; do
    case "$arg" in --no-link|--no-claude-md) old_args+=("$arg") ;; esac
  done
  exec bash "$ROOT/install.sh" ${old_args[@]+"${old_args[@]}"}
fi

# Re-running from a checkout updates it first, then restarts with the new installer.
if [ "$FETCHED" -eq 0 ] && [ -e "$ROOT/.git" ]; then
  before="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)"
  clp_self_update "$ROOT"
  if [ "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)" != "$before" ]; then
    CLP_NO_PULL=1 exec bash "$ROOT/install.sh" ${ARGS[@]+"${ARGS[@]}"}
  fi
fi

# Flags win over remembered choices; default is on.
LINK="${LINK:-$(clp_opt_get link)}"; LINK="${LINK:-1}"
TOUCH_CLAUDE_MD="${TOUCH_CLAUDE_MD:-$(clp_opt_get claude_md)}"; TOUCH_CLAUDE_MD="${TOUCH_CLAUDE_MD:-1}"
HOOKS="${HOOKS:-$(clp_opt_get hooks)}"; HOOKS="${HOOKS:-1}"
AUTO_UPDATE="${AUTO_UPDATE:-$(clp_opt_get auto_update)}"; AUTO_UPDATE="${AUTO_UPDATE:-1}"
CLP_BIN_DIR="${CLP_BIN_DIR:-$(clp_opt_get bin_dir)}"; CLP_BIN_DIR="${CLP_BIN_DIR:-$HOME/.local/bin}"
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
clp_install_tree "$ROOT/core/hooks"  "$CLP_HUB/hooks"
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

# --- 4. hooks in settings.json ----------------------------------------------------
if command -v python3 >/dev/null 2>&1; then
  python3 -I "$ROOT/lib/settings_hooks.py" "$CLAUDE_HOME/settings.json" "$CLP_HUB/hooks" "$HOOKS" "$AUTO_UPDATE" || true
else
  clp_warn "python3 not found: hooks and auto-update are not registered"
fi
# branch: the only one the auto-updater installs from (empty = pinned)
BRANCH="$(git -C "$ROOT" symbolic-ref -q --short HEAD 2>/dev/null || true)"
printf 'link=%s\nclaude_md=%s\nhooks=%s\nauto_update=%s\nbin_dir=%s\nclaude_home=%s\nbranch=%s\n' \
  "$LINK" "$TOUCH_CLAUDE_MD" "$HOOKS" "$AUTO_UPDATE" "$CLP_BIN_DIR" "$CLAUDE_HOME" "$BRANCH" > "$CLP_HUB/.options"
if [ -e "$ROOT/.git" ]; then git -C "$ROOT" rev-parse HEAD > "$CLP_HUB/.installed-rev" 2>/dev/null || true; fi

# --- 5. clp command -------------------------------------------------------------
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

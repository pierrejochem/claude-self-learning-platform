#!/usr/bin/env bash
# Removes everything the installer put in place. Your knowledge is kept unless --purge is given.
set -euo pipefail
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$SELF/lib/common.sh"
CLP_BIN_DIR="${CLP_BIN_DIR:-$(clp_opt_get bin_dir)}"; CLP_BIN_DIR="${CLP_BIN_DIR:-$HOME/.local/bin}"
PURGE=0
[ "${1:-}" = "--purge" ] && PURGE=1

echo "Uninstalling Claude Self-Learning Platform"
if command -v python3 >/dev/null 2>&1; then
  python3 -I "$SELF/lib/settings_hooks.py" "$CLAUDE_HOME/settings.json" "$CLP_HUB/hooks" 0 0 || true
fi
if [ -f "$CLP_MANIFEST" ]; then
  while IFS="$(printf '\t')" read -r hash path; do
    [ -n "${path:-}" ] || continue
    [ -f "$path" ] || continue
    if [ "$(clp_sha256 "$path")" = "$hash" ]; then
      rm -f "$path"; echo "  - $path"
    else
      echo "  ! kept (modified by you): $path"
    fi
    rm -f "$path.clp-new"
  done < "$CLP_MANIFEST"
  rm -f "$CLP_MANIFEST"
fi
clp_remove_block "$CLAUDE_HOME/CLAUDE.md"
if [ -L "$CLP_BIN_DIR/clp" ]; then rm -f "$CLP_BIN_DIR/clp"; echo "  - $CLP_BIN_DIR/clp"; fi
rm -f "$CLP_HUB/.platform-root" "$CLP_HUB/.options" "$CLP_HUB/.installed-rev" "$CLP_HUB/.last-update-check" "$CLP_HUB/update.log"
rm -rf "$CLP_HUB/state"

if [ "$PURGE" -eq 1 ]; then
  rm -rf "$CLP_HUB"; echo "  - $CLP_HUB (purged, including all central knowledge)"
else
  echo "Central knowledge kept in $CLP_HUB (use --purge to delete it)."
fi
# remove now-empty directories, ignore the rest
find "$CLAUDE_HOME/agents" "$CLAUDE_HOME/skills" "$CLP_HUB" -type d -empty -delete 2>/dev/null || true
echo "Per-project .agent/ folders are never touched."

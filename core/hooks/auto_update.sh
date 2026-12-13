#!/usr/bin/env bash
# Claude Code SessionStart hook: update the platform in the background, at most once a day.
# Without --run it only starts the worker and returns at once, printing nothing.
set -u
HUB="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$HUB/update.log"

if [ "${1:-}" != "--run" ]; then
  nohup bash "${BASH_SOURCE[0]}" --run </dev/null >>"$LOG" 2>&1 &
  exit 0
fi

# Everything runs from main(): the update may replace this very file while bash reads it.
main() {
  local root now last lock branch head
  root="$(cat "$HUB/.platform-root" 2>/dev/null)"
  [ -n "$root" ] && [ -e "$root/.git" ] || return 0

  now="$(date +%s)"
  last="$(cat "$HUB/.last-update-check" 2>/dev/null || echo 0)"
  [ $((now - last)) -ge "${CLP_UPDATE_INTERVAL:-86400}" ] || return 0

  lock="$HUB/.update-lock"
  find "$lock" -maxdepth 0 -mmin +60 -exec rmdir {} \; 2>/dev/null
  mkdir "$lock" 2>/dev/null || return 0
  # shellcheck disable=SC2064
  trap "rmdir '$lock' 2>/dev/null" EXIT
  echo "$now" > "$HUB/.last-update-check"
  if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 1000 ]; then : > "$LOG"; fi

  export CLP_HUB="$HUB"
  CLAUDE_HOME="$(sed -n 's/^claude_home=//p' "$HUB/.options" 2>/dev/null)"
  export CLAUDE_HOME="${CLAUDE_HOME:-$(dirname "$HUB")}"
  # shellcheck source=/dev/null
  . "$root/lib/common.sh"

  # Unattended: only the installed branch, and only exactly what was published.
  branch="$(clp_opt_get branch)"
  [ -n "$branch" ] && [ "$(git -C "$root" symbolic-ref -q --short HEAD)" = "$branch" ] || return 0
  clp_self_update "$root"
  [ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ] || return 0
  # explicit flags: the user's git config or ignore files must not hide anything that gets installed
  [ -z "$(git -C "$root" status --porcelain --untracked-files=all --ignored -- core stacks lib bin install.sh VERSION \
    | grep -v '\.DS_Store$')" ] || return 0
  head="$(git -C "$root" rev-parse HEAD)"
  [ "$head" = "$(git -C "$root" rev-parse -q --verify '@{u}')" ] || return 0
  [ "$head" != "$(cat "$HUB/.installed-rev" 2>/dev/null)" ] || return 0
  echo "$(date '+%F %T') installing $head"
  CLP_NO_PULL=1 bash "$root/install.sh"
}
main; exit

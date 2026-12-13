#!/usr/bin/env bash
# Shared helpers for install.sh, uninstall.sh and bin/clp.
# Compatible with bash 3.2 (macOS default) -- no associative arrays, no mapfile.

CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"
CLP_HUB="${CLP_HUB:-$CLAUDE_HOME/learning-hub}"
CLP_MANIFEST="${CLP_MANIFEST:-$CLP_HUB/.manifest}"
CLP_BEGIN="<!-- CLAUDE-SELF-LEARNING-PLATFORM:BEGIN -->"
CLP_END="<!-- CLAUDE-SELF-LEARNING-PLATFORM:END -->"

clp_log()  { printf '%s\n' "$*"; }
clp_warn() { printf 'warning: %s\n' "$*" >&2; }
clp_die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

clp_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

# Portable replacement for `readlink -f` (macOS has none).
clp_resolve() {
  local p="$1" d
  while [ -L "$p" ]; do
    d="$(cd "$(dirname "$p")" && pwd)"
    p="$(readlink "$p")"
    case "$p" in /*) ;; *) p="$d/$p" ;; esac
  done
  d="$(cd "$(dirname "$p")" && pwd)"
  printf '%s/%s\n' "$d" "$(basename "$p")"
}

# ---- manifest: "<sha256><TAB><path>" for every file we installed -------------
clp_manifest_get() {
  [ -f "$CLP_MANIFEST" ] || return 0
  awk -F'\t' -v p="$1" '$2==p {print $1}' "$CLP_MANIFEST"
}

clp_manifest_set() {
  local path="$1" hash="$2" tmp
  mkdir -p "$(dirname "$CLP_MANIFEST")"
  tmp="$(mktemp)"
  if [ -f "$CLP_MANIFEST" ]; then
    awk -F'\t' -v p="$path" '$2!=p' "$CLP_MANIFEST" > "$tmp"
  fi
  printf '%s\t%s\n' "$hash" "$path" >> "$tmp"
  mv "$tmp" "$CLP_MANIFEST"
}

clp_manifest_del() {
  [ -f "$CLP_MANIFEST" ] || return 0
  local tmp; tmp="$(mktemp)"
  awk -F'\t' -v p="$1" '$2!=p' "$CLP_MANIFEST" > "$tmp"
  mv "$tmp" "$CLP_MANIFEST"
}

# Install one managed file.
#  - missing                       -> copy
#  - identical                     -> record only
#  - unchanged since we installed  -> overwrite with the new version
#  - modified by the user          -> keep it, write "<file>.clp-new" next to it
clp_install_file() {
  local src="$1" dst="$2" sh dh mh
  sh="$(clp_sha256 "$src")"
  mkdir -p "$(dirname "$dst")"
  if [ ! -e "$dst" ]; then
    cp "$src" "$dst"; clp_manifest_set "$dst" "$sh"
    clp_log "  + $dst"; return 0
  fi
  dh="$(clp_sha256 "$dst")"
  if [ "$dh" = "$sh" ]; then clp_manifest_set "$dst" "$sh"; return 0; fi
  mh="$(clp_manifest_get "$dst")"
  if [ -n "$mh" ] && [ "$mh" = "$dh" ]; then
    cp "$src" "$dst"; clp_manifest_set "$dst" "$sh"
    clp_log "  ~ $dst (updated)"; return 0
  fi
  cp "$src" "$dst.clp-new"
  clp_log "  ! $dst has local changes -> kept; new version written to $dst.clp-new"
}

# Install every file of a directory tree (managed files).
clp_install_tree() {
  local src="${1%/}" dst="${2%/}" f rel
  [ -d "$src" ] || return 0
  while IFS= read -r f; do
    rel="${f#"$src"/}"
    clp_install_file "$f" "$dst/$rel"
  done < <(find "$src" -type f ! -name '.DS_Store' | sort)
}

# Insert or replace the marked block inside ~/.claude/CLAUDE.md.
clp_update_block() {
  local target="$1" block="$2" tmp
  mkdir -p "$(dirname "$target")"
  if [ ! -f "$target" ]; then
    cp "$block" "$target"; clp_log "  + $target"; return 0
  fi
  if [ "${CLP_NO_BACKUP:-0}" != "1" ] && [ ! -f "$target.clp-backup" ]; then cp "$target" "$target.clp-backup"; fi
  tmp="$(mktemp)"
  if grep -Fq "$CLP_BEGIN" "$target"; then
    awk -v b="$CLP_BEGIN" -v e="$CLP_END" -v f="$block" '
      index($0,b) { while ((getline line < f) > 0) print line; skip=1; next }
      skip && index($0,e) { skip=0; next }
      !skip { print }' "$target" > "$tmp"
    clp_log "  ~ $target (platform block refreshed)"
  else
    { cat "$target"; printf '\n\n'; cat "$block"; } > "$tmp"
    clp_log "  ~ $target (platform block appended)"
  fi
  cat "$tmp" > "$target"; rm -f "$tmp"
}

clp_remove_block() {
  local target="$1" tmp
  [ -f "$target" ] || return 0
  grep -Fq "$CLP_BEGIN" "$target" || return 0
  tmp="$(mktemp)"
  awk -v b="$CLP_BEGIN" -v e="$CLP_END" '
    index($0,b) { skip=1; next }
    skip && index($0,e) { skip=0; next }
    !skip { print }' "$target" > "$tmp"
  cat "$tmp" > "$target"; rm -f "$tmp"
  clp_log "  - platform block removed from $target"
}

# Fast-forward a git checkout of the platform. Leaves it alone when detached
# (pinned tag), without upstream, or with local changes. Never fails the caller.
clp_self_update() { # root
  local root="$1"
  [ -z "${CLP_NO_PULL:-}" ] && [ -e "$root/.git" ] && command -v git >/dev/null 2>&1 || return 0
  git -C "$root" symbolic-ref -q HEAD >/dev/null 2>&1 || return 0
  git -C "$root" rev-parse -q --verify '@{u}' >/dev/null 2>&1 || return 0
  if [ -n "$(git -C "$root" status --porcelain --untracked-files=no)" ]; then
    clp_warn "$root has local changes; not pulling"; return 0
  fi
  GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes -o ConnectTimeout=10}" \
    git -C "$root" pull --ff-only --quiet || clp_warn "could not update $root; using the current version"
}

# ---- options remembered between runs: "key=value" ----------------------------
clp_opt_get() { [ -f "$CLP_HUB/.options" ] && sed -n "s/^$1=//p" "$CLP_HUB/.options"; return 0; }

# ---- tiny "key: value" reader for stack.yml (repeated keys allowed) ----------
clp_yml_values() { # file key
  awk -v k="$2" '
    { i = index($0, ":"); if (i == 0) next
      key = substr($0, 1, i-1)
      if (key == k) { v = substr($0, i+1); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); print v } }' "$1"
}
clp_yml_first() { clp_yml_values "$1" "$2" | head -n 1; }

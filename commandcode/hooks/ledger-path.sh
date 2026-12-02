#!/usr/bin/env bash
# Print the requirements ledger path for a project directory. The agent and the
# Stop hook both call this, so they agree on one path without sharing env vars.
#
# Keyed on the checkout's root, so a call from any subdirectory finds the same
# ledger, while each worktree and grunt worker gets its own instead of
# inheriting the planner's open lines. Handoff carries open lines forward when
# work moves to a fresh session.
set -euo pipefail

# Slice the slug by bytes, not characters, so a UTF-8 path cannot produce a
# filename longer than the filesystem allows.
export LC_ALL=C

dir="${1:-${COMMANDCODE_PROJECT_DIR:-$PWD}}"
# Git Bash receives Windows paths (C:\proj or C:/proj) from the hook, and cannot
# cd into them. cygpath exists only there, so this is a no-op elsewhere.
if command -v cygpath >/dev/null 2>&1; then
  case "$dir" in
    [A-Za-z]:[\\/]* | *\\*) dir=$(cygpath -u "$dir") ;;
  esac
fi
# CDPATH would let a bare relative path resolve somewhere else and add a line.
case "$dir" in
  /*) ;;
  *) dir="./$dir" ;;
esac
# Fail rather than silently keying on a path the caller did not mean.
physical=$(cd "$dir" && pwd -P)

# Resolve to the checkout root. Inherited git overrides would point the probe
# somewhere else, so clear them for this one call and fall back only when git
# genuinely reports no repository.
root=$(
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE 2>/dev/null || true
  git -C "$physical" rev-parse --show-toplevel 2>/dev/null
) || root=""
[ -n "$root" ] || root="$physical"
# git prints a Windows root as C:/... and the drive colon is illegal in a
# filename, so convert it the same way as the input path.
if command -v cygpath >/dev/null 2>&1; then
  case "$root" in
    [A-Za-z]:[\\/]* | *\\*) root=$(cygpath -u "$root") ;;
  esac
fi

slug=$(printf '%s' "$root" | sed 's|/|-|g; s|^-||')
# Defense in depth: no character the target filesystem rejects in a filename.
slug=$(printf '%s' "$slug" | tr -c 'A-Za-z0-9._-' '_')
slug=${slug:0:120}

# sha256sum on GNU/Windows (Git Bash), shasum on macOS. Either names one ledger
# per checkout; the two never need to agree across machines.
if command -v sha256sum >/dev/null 2>&1; then
  hash=$(printf '%s' "$root" | sha256sum | cut -c1-8)
elif command -v shasum >/dev/null 2>&1; then
  hash=$(printf '%s' "$root" | shasum -a 256 | cut -c1-8)
elif command -v cksum >/dev/null 2>&1; then
  hash=$(printf '%s' "$root" | cksum | cut -d' ' -f1)
else
  echo "no hash tool available (need sha256sum, shasum, or cksum)" >&2
  exit 1
fi
[ -n "$hash" ]
mkdir -p "$HOME/.commandcode/ledgers"
printf '%s\n' "$HOME/.commandcode/ledgers/$slug-$hash.md"

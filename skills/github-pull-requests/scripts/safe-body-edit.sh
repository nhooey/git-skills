#!/bin/sh
# Thin shim delegating optimistic-concurrency body edits to `git-marshal edit-body`.
set -eu

if ! command -v git-marshal >/dev/null 2>&1; then
  printf '%s\n' "git-marshal not found on PATH: install git-marshal or use the Nix-installed skill" >&2
  exit 2
fi

case "${1:-}" in
-*)
  exec git-marshal edit-body "$@"
  ;;
esac

if [ "$#" -ne 4 ]; then
  printf '%s\n' "Usage: safe-body-edit.sh <owner/repo> <number> <base-file> <new-file>" >&2
  printf '%s\n' "   or: safe-body-edit.sh [--repo <owner/repo>] --pr <number> --base-file <path> --new-file <path>" >&2
  exit 2
fi

exec git-marshal edit-body --repo "$1" --pr "$2" --base-file "$3" --new-file "$4"

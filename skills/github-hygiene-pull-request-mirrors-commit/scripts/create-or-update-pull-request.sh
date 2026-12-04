#!/bin/sh
# Thin shim delegating commit-mirrored pull request render/sync/check to `git-marshal`.
set -eu

if ! command -v git-marshal >/dev/null 2>&1; then
  printf '%s\n' "git-marshal not found on PATH: install git-marshal or use the Nix-installed skill" >&2
  exit 2
fi

case "${1:-}" in
render | sync | check | --help | -h | --version | -V)
  exec git-marshal "$@"
  ;;
*)
  exec git-marshal sync "$@"
  ;;
esac

#!/bin/sh
# Thin shim delegating repository activity queries to `git-marshal activity`.
set -eu

if ! command -v git-marshal >/dev/null 2>&1; then
  printf '%s\n' "git-marshal not found on PATH: install git-marshal or use the Nix-installed skill" >&2
  exit 2
fi

exec git-marshal activity "$@"

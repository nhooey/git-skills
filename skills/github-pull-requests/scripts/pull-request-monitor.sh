#!/bin/sh
# Thin shim delegating pull request polling to `git-marshal watch`.
set -eu

if ! command -v git-marshal >/dev/null 2>&1; then
  printf '%s\n' "git-marshal not found on PATH: install git-marshal or use the Nix-installed skill" >&2
  exit 2
fi

exec git-marshal watch "$@"

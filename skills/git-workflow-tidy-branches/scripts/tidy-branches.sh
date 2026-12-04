#!/bin/sh
# Thin shim delegating branch tidying to `git-worktree-manager branches`.
set -eu

if ! command -v git-worktree-manager >/dev/null 2>&1; then
  printf '%s\n' "git-worktree-manager not found on PATH: install git-worktree-manager or use the Nix-installed skill" >&2
  exit 2
fi

exec git-worktree-manager branches "$@"

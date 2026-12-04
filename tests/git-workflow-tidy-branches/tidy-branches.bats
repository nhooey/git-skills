#!/usr/bin/env bats
# tidy-branches.sh: thin POSIX sh shim delegating to `git-worktree-manager branches`.

setup() {
  shim="$BATS_TEST_DIRNAME/../../skills/git-workflow-tidy-branches/scripts/tidy-branches.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
}

@test "forwards all arguments to git-worktree-manager branches" {
  cat >"$bin/git-worktree-manager" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-worktree-manager"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --apply --format json feature-a
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "branches" ]
  [ "${lines[1]}" = "--apply" ]
  [ "${lines[2]}" = "--format" ]
  [ "${lines[3]}" = "json" ]
  [ "${lines[4]}" = "feature-a" ]
}

@test "exits 2 with an error when git-worktree-manager is missing" {
  sh_bin=$(command -v sh)
  run env PATH="$bin" "$sh_bin" "$shim"
  [ "$status" -eq 2 ]
  [[ "$output" == *"git-worktree-manager not found on PATH"* ]]
}

@test "smoke-tests real git-worktree-manager branches --help" {
  run sh "$shim" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--apply"* ]]
}

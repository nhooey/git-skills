#!/usr/bin/env bats
# pull-request-table.sh: thin POSIX sh shim delegating to `git-marshal status`.

setup() {
  shim="$BATS_TEST_DIRNAME/../../skills/github-workflow-pull-request-status-line/scripts/pull-request-table.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
}

@test "forwards all arguments to git-marshal status" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --repo octo/widgets --format line
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "status" ]
  [ "${lines[1]}" = "--repo" ]
  [ "${lines[2]}" = "octo/widgets" ]
  [ "${lines[3]}" = "--format" ]
  [ "${lines[4]}" = "line" ]
}

@test "exits 2 when git-marshal is missing" {
  sh_bin=$(command -v sh)
  run env PATH="$bin" "$sh_bin" "$shim"
  [ "$status" -eq 2 ]
  [[ "$output" == *"git-marshal not found on PATH"* ]]
}

@test "smoke-tests real git-marshal status --help" {
  run sh "$shim" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--format"* ]]
}

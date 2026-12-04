#!/usr/bin/env bats
# pull-request-monitor.sh: thin POSIX sh shim delegating to `git-marshal watch`.

setup() {
  shim="$BATS_TEST_DIRNAME/../../skills/github-workflow-pull-request-watcher/scripts/pull-request-monitor.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
}

@test "forwards all arguments to git-marshal watch" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --pr 7 --repo octo/widgets --quiet-initial --interval 15
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "watch" ]
  [ "${lines[1]}" = "--pr" ]
  [ "${lines[2]}" = "7" ]
  [ "${lines[3]}" = "--repo" ]
  [ "${lines[4]}" = "octo/widgets" ]
  [ "${lines[5]}" = "--quiet-initial" ]
  [ "${lines[6]}" = "--interval" ]
  [ "${lines[7]}" = "15" ]
}

@test "exits 2 when git-marshal is missing" {
  sh_bin=$(command -v sh)
  run env PATH="$bin" "$sh_bin" "$shim" --pr 7
  [ "$status" -eq 2 ]
  [[ "$output" == *"git-marshal not found on PATH"* ]]
}

@test "smoke-tests real git-marshal watch --help" {
  run sh "$shim" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--quiet-initial"* ]]
}

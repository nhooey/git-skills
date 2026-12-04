#!/usr/bin/env bats
# github-repo-activity.sh: thin POSIX sh shim delegating to `git-marshal activity`.

setup() {
  shim="$BATS_TEST_DIRNAME/../../skills/github-workflow-repo-activity/scripts/github-repo-activity.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
}

@test "forwards all arguments to git-marshal activity" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --repo octo/widgets --user octocat --since 2026-10-18T00:00:00Z --json
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "activity" ]
  [ "${lines[1]}" = "--repo" ]
  [ "${lines[2]}" = "octo/widgets" ]
  [ "${lines[3]}" = "--user" ]
  [ "${lines[4]}" = "octocat" ]
  [ "${lines[5]}" = "--since" ]
  [ "${lines[6]}" = "2026-10-18T00:00:00Z" ]
  [ "${lines[7]}" = "--json" ]
}

@test "exits 2 when git-marshal is missing" {
  sh_bin=$(command -v sh)
  run env PATH="$bin" "$sh_bin" "$shim" --user octocat --since 2026-10-18T00:00:00Z
  [ "$status" -eq 2 ]
  [[ "$output" == *"git-marshal not found on PATH"* ]]
}

@test "smoke-tests real git-marshal activity --help" {
  run sh "$shim" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--since"* ]]
}

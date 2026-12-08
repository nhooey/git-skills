#!/usr/bin/env bats
# create-or-update-pull-request.sh: thin POSIX sh shim delegating to `git-marshal`.

setup() {
  shim="$BATS_TEST_DIRNAME/../../skills/github-pull-requests/scripts/create-or-update-pull-request.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
}

@test "forwards render, sync, and check subcommands verbatim to git-marshal" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" render --base main --repo octo/widgets
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "render" ]
  [ "${lines[1]}" = "--base" ]
  [ "${lines[2]}" = "main" ]

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" check --quiet
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "check" ]
  [ "${lines[1]}" = "--quiet" ]
}

@test "defaults to sync when no subcommand is given" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --draft
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "sync" ]
  [ "${lines[1]}" = "--draft" ]
}

@test "forwards --allow-merge-commits for subtree-import opt-in across subcommands" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" sync --allow-merge-commits --base main
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "sync" ]
  [ "${lines[1]}" = "--allow-merge-commits" ]
  [ "${lines[2]}" = "--base" ]
  [ "${lines[3]}" = "main" ]

  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --allow-merge-commits
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "sync" ]
  [ "${lines[1]}" = "--allow-merge-commits" ]
}

@test "offline render never touches secretspec when GH_TOKEN and GITHUB_TOKEN are unset" {
  cat >"$bin/secretspec" <<'EOF'
#!/bin/sh
echo "secretspec must not be invoked" >&2
exit 99
EOF
  chmod u+x "$bin/secretspec"

  repo="$BATS_TEST_TMPDIR/repo-offline"
  git init --quiet --initial-branch main "$repo"
  cd "$repo"
  git config user.name Test
  git config user.email test@example.com
  git remote add origin https://github.com/octo/widgets.git
  git commit --quiet --allow-empty --message Start
  git switch --quiet --create feature
  git commit --quiet --allow-empty --message "Add widget" --message "Why."

  run env -u GH_TOKEN -u GITHUB_TOKEN PATH="$bin:$PATH" sh "$shim" render --base main
  [ "$status" -eq 0 ]
  [[ "$output" == *"Add widget"* ]]
}

@test "exits 2 with an error when git-marshal is missing" {
  sh_bin=$(command -v sh)
  run env PATH="$bin" "$sh_bin" "$shim" render
  [ "$status" -eq 2 ]
  [[ "$output" == *"git-marshal not found on PATH"* ]]
}

@test "smoke-tests real git-marshal render in a throwaway repository" {
  repo="$BATS_TEST_TMPDIR/repo"
  git init --quiet --initial-branch main "$repo"
  cd "$repo"
  git config user.name Test
  git config user.email test@example.com
  git remote add origin https://github.com/octo/widgets.git
  git commit --quiet --allow-empty --message Start
  git switch --quiet --create feature
  git commit --quiet --allow-empty --message "Add widget" --message "Why the widget exists."

  run sh "$shim" render --base main
  [ "$status" -eq 0 ]
  [[ "$output" == *"Add widget"* ]]
  [[ "$output" == *"Why the widget exists."* ]]
}

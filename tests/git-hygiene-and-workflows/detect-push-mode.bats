#!/usr/bin/env bats
# detect-push-mode.sh: push-mode detection probe wrapping `gh` via `git-marshal auth exec`.

setup() {
  script="$BATS_TEST_DIRNAME/../../skills/git-hygiene-and-workflows/scripts/detect-push-mode.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  repo="$BATS_TEST_TMPDIR/repo"
  export GIT_CONFIG_NOSYSTEM=1
  mkdir -p "$bin"

  git init --quiet --initial-branch main "$repo"
  cd "$repo"
  git config user.name Test
  git config user.email test@example.com
  git commit --quiet --allow-empty --message Start
  git switch --quiet --create feature

  cat >"$bin/gh" <<'EOF'
#!/bin/sh
case "$*" in
*"--state all"*) echo "1" ;;
*"--state open"*) echo "42" ;;
*) echo "" ;;
esac
EOF
  chmod u+x "$bin/gh"
}

@test "wraps gh with git-marshal auth exec when GH_TOKEN and GITHUB_TOKEN are unset" {
  log="$BATS_TEST_TMPDIR/marshal.log"
  cat >"$bin/git-marshal" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >>"$log"
if [ "\$1" = "auth" ] && [ "\$2" = "exec" ]; then
  while [ "\$#" -gt 0 ] && [ "\$1" != "--" ]; do shift; done
  [ "\$1" = "--" ] && shift
  exec "\$@"
fi
exit 99
EOF
  chmod u+x "$bin/git-marshal"

  run env -u GH_TOKEN -u GITHUB_TOKEN PATH="$bin:$PATH" bash "$script"
  [ "$status" -eq 0 ]
  [[ "$output" == *"branch=feature"* ]]
  [[ "$output" == *"pr_history=yes"* ]]
  [[ "$output" == *"open_pr=42"* ]]
  [[ "$output" == *"recommended_mode=2"* ]]
  grep -qF 'auth exec --quiet --reason Check pull request history for push mode detection -- gh pr list --state all' "$log"
  grep -qF 'auth exec --quiet --reason Check open pull request for branch feature -- gh pr list --head feature --state open' "$log"
}

@test "honors SECRETSPEC_REASON when wrapping gh" {
  log="$BATS_TEST_TMPDIR/reason.log"
  cat >"$bin/git-marshal" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >>"$log"
if [ "\$1" = "auth" ] && [ "\$2" = "exec" ]; then
  while [ "\$#" -gt 0 ] && [ "\$1" != "--" ]; do shift; done
  [ "\$1" = "--" ] && shift
  exec "\$@"
fi
exit 99
EOF
  chmod u+x "$bin/git-marshal"

  run env -u GH_TOKEN -u GITHUB_TOKEN SECRETSPEC_REASON="Audit push mode" PATH="$bin:$PATH" bash "$script"
  [ "$status" -eq 0 ]
  grep -qF 'auth exec --quiet --reason Audit push mode -- gh pr list --state all' "$log"
}

@test "calls gh directly without git-marshal auth exec when GH_TOKEN is set" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "git-marshal must not be called when GH_TOKEN is set" >&2
exit 99
EOF
  chmod u+x "$bin/git-marshal"

  run env GH_TOKEN=test-token PATH="$bin:$PATH" bash "$script"
  [ "$status" -eq 0 ]
  [[ "$output" == *"pr_history=yes"* ]]
  [[ "$output" == *"open_pr=42"* ]]
}

@test "outside a git worktree stays offline without invoking gh, git-marshal, or secretspec" {
  outside="$BATS_TEST_TMPDIR/outside"
  mkdir -p "$outside"
  cd "$outside"

  for tool in gh git-marshal secretspec; do
    cat >"$bin/$tool" <<EOF
#!/bin/sh
echo "$tool must not be invoked offline" >&2
exit 99
EOF
    chmod u+x "$bin/$tool"
  done

  run env -u GH_TOKEN -u GITHUB_TOKEN PATH="$bin:$PATH" bash "$script"
  [ "$status" -eq 0 ]
  [[ "$output" == *"pr_history=unknown"* ]]
  [[ "$output" == *"recommended_mode=2"* ]]
}

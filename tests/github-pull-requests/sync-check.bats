#!/usr/bin/env bats
# pull-request-sync-check.sh: PostToolUse hook delegating sync/check to `git-marshal`.

setup() {
  hook="$BATS_TEST_DIRNAME/../../skills/github-pull-requests/scripts/pull-request-sync-check.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  export HOME="$BATS_TEST_TMPDIR/home"
  export CLAUDE_CONFIG_DIR="$HOME/.claude"
  export CLAUDE_PLUGIN_DATA="$BATS_TEST_TMPDIR/plugin-data"
  export CLAUDE_PROJECT_DIR="$BATS_TEST_TMPDIR/repo"
  export GIT_CONFIG_NOSYSTEM=1
  export TMPDIR="$BATS_TEST_TMPDIR"
  export GH_TOKEN="test-token"
  mkdir -p "$HOME" "$bin"

  repo=$CLAUDE_PROJECT_DIR
  git init --quiet --initial-branch main "$repo"
  cd "$repo"
  git config user.name Test
  git config user.email test@example.com
  git commit --quiet --allow-empty --message Start
  git update-ref refs/remotes/origin/main HEAD
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  git switch --quiet --create feature
  git commit --quiet --allow-empty --message "Add widget" --message "Why."

  cat >"$bin/gh" <<'EOF'
#!/bin/sh
printf '%s\n' '{"number":7,"url":"https://github.com/octo/widgets/pull/7"}'
EOF
  chmod u+x "$bin/gh"
}

run_hook() {
  local cmd=$1
  local session=${2:-sess-1}
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n --arg c "$cmd" --arg cwd "$repo" --arg sid "$session" \
      '{tool_name:"Bash", tool_input:{command:$c}, tool_response:{exit_code:0}, cwd:$cwd, session_id:$sid}'
  )
}

run_antigravity_hook() {
  local cmd=$1
  local session=${2:-ag-sess-1}
  local stdout=${3:-}
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n --arg c "$cmd" --arg cwd "$repo" --arg sid "$session" --arg out "$stdout" \
      '{tool_name:"run_command", tool_input:{CommandLine:$c}, tool_response:{exit_code:0, stdout:$out}, cwd:$cwd, session_id:$sid}'
  )
}

@test "stays silent for unrelated Bash commands" {
  run_hook "ls -la"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "after git push runs git-marshal sync and emits watcher reminder once per session" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "synced https://github.com/octo/widgets/pull/7"
EOF
  chmod u+x "$bin/git-marshal"

  run_hook "git push -u origin feature" "sess-push"
  [ "$status" -eq 0 ]
  [[ "$(jq -r .systemMessage <<<"$output")" == *"Re-synced PR #7 (octo/widgets)"* ]]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *"git-marshal watch --pr 7 --repo octo/widgets"* ]]

  # Second push in the same session suppresses the duplicate watcher reminder.
  run_hook "git push --force-with-lease" "sess-push"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.hookSpecificOutput.additionalContext // ""' <<<"$output")" = "" ]
}

@test "after git push reports exit 3 hand-edited body refusal" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "body holds unfolded text" >&2
exit 3
EOF
  chmod u+x "$bin/git-marshal"

  run_hook "git push" "sess-refuse"
  [ "$status" -eq 0 ]
  [[ "$(jq -r .systemMessage <<<"$output")" == *"did not overwrite it after this push"* ]]
}

@test "after git commit --amend reports drift from git-marshal check" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "title differs"
exit 1
EOF
  chmod u+x "$bin/git-marshal"

  run_hook "git commit --amend --no-edit" "sess-amend"
  [ "$status" -eq 0 ]
  [[ "$(jq -r .systemMessage <<<"$output")" == *"no longer matches its commits"* ]]
  [[ "$(jq -r .systemMessage <<<"$output")" == *"title differs"* ]]
}

@test "stays silent for unrelated Antigravity run_command payloads" {
  run_antigravity_hook "ls -la"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "Antigravity run_command git push syncs and emits combined watch reminder once" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "synced https://github.com/octo/widgets/pull/7"
EOF
  chmod u+x "$bin/git-marshal"

  run_antigravity_hook "git push -u origin feature" "ag-push"
  [ "$status" -eq 0 ]
  [[ "$(jq -r .systemMessage <<<"$output")" == *"Re-synced PR #7 (octo/widgets)"* ]]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *'git-marshal watch --pr octo/widgets#7 --comment "<PR title>" --quiet-initial --exit-on-event'* ]]

  run_antigravity_hook "git push --force-with-lease" "ag-push"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.hookSpecificOutput.additionalContext // ""' <<<"$output")" = "" ]
}

@test "Antigravity run_command git-marshal sync and pr sync wrapper remind without re-syncing" {
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "should not re-run git-marshal" >&2
exit 99
EOF
  chmod u+x "$bin/git-marshal"

  run_antigravity_hook "git-marshal sync --range origin/main..HEAD" "ag-sync-stdout" \
    "created https://github.com/octo/widgets/pull/42"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.systemMessage // ""' <<<"$output")" = "" ]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *'git-marshal watch --pr octo/widgets#42 --comment "<PR title>" --quiet-initial --exit-on-event'* ]]

  run_antigravity_hook "repo-cli pr sync --range origin/main..HEAD" "ag-sync-wrapper" ""
  [ "$status" -eq 0 ]
  [ "$(jq -r '.systemMessage // ""' <<<"$output")" = "" ]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *'git-marshal watch --pr octo/widgets#7 --comment "<PR title>" --quiet-initial --exit-on-event'* ]]
}

@test "Antigravity toolCall.args.CommandLine payload falls back to gh pr list" {
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n --arg c "git-marshal sync --range origin/main..HEAD" --arg cwd "$repo" \
      '{toolCall:{name:"run_command", args:{CommandLine:$c}}, cwd:$cwd, conversationId:"ag-native-1"}'
  )
  [ "$status" -eq 0 ]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *'git-marshal watch --pr octo/widgets#7 --comment "<PR title>" --quiet-initial --exit-on-event'* ]]
}

@test "bump run emits combined watcher reminder for opened PRs and stays silent when none open" {
  run_antigravity_hook "nix-flake-bump-cascade run --plan plan.json" "ag-bump-none" \
    "no pull requests opened"
  [ "$status" -eq 0 ]
  [ -z "$output" ]

  run_antigravity_hook "repo-cli bump run --plan plan.json" "ag-bump-many" \
    "opened https://github.com/octo/alpha/pull/12
opened https://github.com/octo/beta/pull/34
duplicate https://github.com/octo/alpha/pull/12"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.systemMessage // ""' <<<"$output")" = "" ]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *'git-marshal watch --pr octo/alpha#12 --pr octo/beta#34 --comment "<PR title>" --quiet-initial --exit-on-event'* ]]

  # A follow-up run in the same session only reminds for newly opened PRs.
  run_antigravity_hook "nix-flake-bump-cascade run --plan plan.json" "ag-bump-many" \
    "opened https://github.com/octo/alpha/pull/12
opened https://github.com/octo/gamma/pull/56"
  [ "$status" -eq 0 ]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *'git-marshal watch --pr octo/gamma#56 --comment "<PR title>" --quiet-initial --exit-on-event'* ]]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" != *"octo/alpha#12"* ]]
}

@test "wraps gh pr list with git-marshal auth exec when GH_TOKEN and GITHUB_TOKEN are unset" {
  log="$BATS_TEST_TMPDIR/marshal.log"
  cat >"$bin/git-marshal" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >>"$log"
if [ "\$1" = "auth" ] && [ "\$2" = "exec" ]; then
  while [ "\$#" -gt 0 ] && [ "\$1" != "--" ]; do shift; done
  [ "\$1" = "--" ] && shift
  exec "\$@"
fi
echo "synced https://github.com/octo/widgets/pull/7"
EOF
  chmod u+x "$bin/git-marshal"

  run env -u GH_TOKEN -u GITHUB_TOKEN SECRETSPEC_REASON="Custom hook reason" PATH="$bin:$PATH" sh "$hook" < <(
    jq -n --arg c "git push -u origin feature" --arg cwd "$repo" \
      '{tool_name:"Bash", tool_input:{command:$c}, tool_response:{exit_code:0}, cwd:$cwd, session_id:"sess-auth-exec"}'
  )
  [ "$status" -eq 0 ]
  [[ "$(jq -r .systemMessage <<<"$output")" == *"Re-synced PR #7 (octo/widgets)"* ]]
  grep -qF 'auth exec --quiet --reason Custom hook reason -- gh pr list' "$log"
}

@test "passes --no-footer to git-marshal sync and check when live PR marker has no attribution footer" {
  log="$BATS_TEST_TMPDIR/no-footer.log"
  cat >"$bin/gh" <<'EOF'
#!/bin/sh
printf '%s\n' '{"number":7,"url":"https://github.com/octo/widgets/pull/7","body":"Why.\n\n[//]: # (pr-body: generated from deadbeef; digest 1234)\n"}'
EOF
  chmod u+x "$bin/gh"

  cat >"$bin/git-marshal" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >>"$log"
if [ "\$1" = "sync" ]; then
  echo "synced https://github.com/octo/widgets/pull/7"
fi
exit 0
EOF
  chmod u+x "$bin/git-marshal"

  run_antigravity_hook "git push -u origin feature" "ag-no-footer-push"
  [ "$status" -eq 0 ]
  grep -qE '^sync --head feature --repo octo/widgets --no-footer$' "$log"

  run_antigravity_hook "git commit --amend --no-edit" "ag-no-footer-amend"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  grep -qE '^check --head feature --repo octo/widgets --no-footer --quiet$' "$log"
}

@test "omits --no-footer when live PR marker is followed by an attribution footer" {
  log="$BATS_TEST_TMPDIR/with-footer.log"
  cat >"$bin/gh" <<'EOF'
#!/bin/sh
printf '%s\n' '{"number":7,"url":"https://github.com/octo/widgets/pull/7","body":"Why.\n\n[//]: # (pr-body: generated from deadbeef; digest 1234)\nAssisted by antigravity:gemini-3-pro\n"}'
EOF
  chmod u+x "$bin/gh"

  cat >"$bin/git-marshal" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >>"$log"
if [ "\$1" = "sync" ]; then
  echo "synced https://github.com/octo/widgets/pull/7"
fi
exit 0
EOF
  chmod u+x "$bin/git-marshal"

  run_antigravity_hook "git push -u origin feature" "ag-with-footer-push"
  [ "$status" -eq 0 ]
  grep -qE '^sync --head feature --repo octo/widgets$' "$log"
}

@test "offline fast paths never invoke git-marshal auth exec or secretspec when tokens are unset" {
  cat >"$bin/secretspec" <<'EOF'
#!/bin/sh
echo "secretspec must not be invoked" >&2
exit 99
EOF
  chmod u+x "$bin/secretspec"

  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
echo "git-marshal must not be invoked" >&2
exit 99
EOF
  chmod u+x "$bin/git-marshal"

  run env -u GH_TOKEN -u GITHUB_TOKEN PATH="$bin:$PATH" sh "$hook" < <(
    jq -n --arg c "git-marshal sync --range origin/main..HEAD" --arg cwd "$repo" \
      '{tool_name:"run_command", tool_input:{CommandLine:$c}, tool_response:{exit_code:0, stdout:"created https://github.com/octo/widgets/pull/42"}, cwd:$cwd, session_id:"ag-offline-sync"}'
  )
  [ "$status" -eq 0 ]
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *"--pr octo/widgets#42"* ]]
}

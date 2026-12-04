#!/usr/bin/env bats
# pull-request-sync-check.sh: PostToolUse hook delegating sync/check to `git-marshal`.

setup() {
  hook="$BATS_TEST_DIRNAME/../../skills/github-hygiene-pull-request-mirrors-commit/scripts/pull-request-sync-check.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  export HOME="$BATS_TEST_TMPDIR/home"
  export CLAUDE_CONFIG_DIR="$HOME/.claude"
  export CLAUDE_PLUGIN_DATA="$BATS_TEST_TMPDIR/plugin-data"
  export CLAUDE_PROJECT_DIR="$BATS_TEST_TMPDIR/repo"
  export GIT_CONFIG_NOSYSTEM=1
  export TMPDIR="$BATS_TEST_TMPDIR"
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

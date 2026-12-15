#!/usr/bin/env bats
# git-post-tool-use.sh: thin PostToolUse shim delegating to `git-marshal post-tool-use`.

setup() {
  hook="$BATS_TEST_DIRNAME/../../skills/github-pull-requests/scripts/git-post-tool-use.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  log="$BATS_TEST_TMPDIR/marshal.log"
  mkdir -p "$bin"

  cat >"$bin/git-marshal" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >"$log"
cat >>"$log"
printf '%s\n' '{"systemMessage":"delegated"}'
EOF
  chmod u+x "$bin/git-marshal"
}

@test "stays silent for unrelated Bash commands without invoking git-marshal" {
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n '{tool_name:"Bash", tool_input:{command:"ls -la"}, cwd:"/tmp"}'
  )
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -e "$log" ]
}

@test "stays silent for unrelated Antigravity run_command payloads without invoking git-marshal" {
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n '{tool_name:"run_command", tool_input:{CommandLine:"ls -la"}, cwd:"/tmp"}'
  )
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -e "$log" ]
}

@test "forwards git push payloads to git-marshal post-tool-use" {
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n '{tool_name:"Bash", tool_input:{command:"git push -u origin feature"}, cwd:"/tmp"}'
  )
  [ "$status" -eq 0 ]
  [ "$(jq -r .systemMessage <<<"$output")" = delegated ]
  [ "$(sed -n 1p "$log")" = "post-tool-use" ]
  grep -qF 'git push -u origin feature' "$log"
}

@test "forwards Antigravity git commit --amend payloads to git-marshal post-tool-use" {
  run env PATH="$bin:$PATH" sh "$hook" < <(
    jq -n '{tool_name:"run_command", tool_input:{CommandLine:"git commit --amend --no-edit"}, cwd:"/tmp"}'
  )
  [ "$status" -eq 0 ]
  [ "$(jq -r .systemMessage <<<"$output")" = delegated ]
  [ "$(sed -n 1p "$log")" = "post-tool-use" ]
  grep -qF 'git commit --amend --no-edit' "$log"
}

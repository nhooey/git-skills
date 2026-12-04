#!/usr/bin/env bats
# safe-body-edit.sh: thin POSIX sh shim delegating to `git-marshal edit-body`.

setup() {
  shim="$BATS_TEST_DIRNAME/../../skills/github-hygiene-gh-cli-gotchas/scripts/safe-body-edit.sh"
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
  cat >"$bin/git-marshal" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
  chmod u+x "$bin/git-marshal"
}

@test "maps 4 positional arguments to git-marshal edit-body flags" {
  run env PATH="$bin:/usr/bin:/bin" sh "$shim" octo/widgets 42 base.md new.md
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "edit-body" ]
  [ "${lines[1]}" = "--repo" ]
  [ "${lines[2]}" = "octo/widgets" ]
  [ "${lines[3]}" = "--pr" ]
  [ "${lines[4]}" = "42" ]
  [ "${lines[5]}" = "--base-file" ]
  [ "${lines[6]}" = "base.md" ]
  [ "${lines[7]}" = "--new-file" ]
  [ "${lines[8]}" = "new.md" ]
}

@test "forwards flag-style arguments verbatim to git-marshal edit-body" {
  run env PATH="$bin:/usr/bin:/bin" sh "$shim" --pr 7 --base-file a.md --new-file b.md
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "edit-body" ]
  [ "${lines[1]}" = "--pr" ]
  [ "${lines[2]}" = "7" ]
}

@test "exits 2 on wrong positional argument count" {
  run env PATH="$bin:/usr/bin:/bin" sh "$shim" octo/widgets 42
  [ "$status" -eq 2 ]
  [[ "$output" == *"Usage: safe-body-edit.sh"* ]]
}

@test "exits 2 when git-marshal is missing" {
  rm "$bin/git-marshal"
  sh_bin=$(command -v sh)
  run env PATH="$bin" "$sh_bin" "$shim" octo/widgets 42 base.md new.md
  [ "$status" -eq 2 ]
  [[ "$output" == *"git-marshal not found on PATH"* ]]
}

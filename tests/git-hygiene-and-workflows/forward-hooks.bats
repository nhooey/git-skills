#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

setup() {
  export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$BATS_TEST_TMPDIR/gitconfig"
  hooks="$BATS_TEST_TMPDIR/hooks"
  bash "$BATS_TEST_DIRNAME/../../scripts/write-forwarding-hooks.sh" \
    "$BATS_TEST_DIRNAME/../../skills/git-hygiene-and-workflows/scripts" "$hooks"
  git config --global user.name Test
  git config --global user.email test@example.com
  git config --global core.hooksPath "$hooks"
  git init --quiet --initial-branch=master "$BATS_TEST_TMPDIR/work"
  cd "$BATS_TEST_TMPDIR/work"
}

own_hook() {
  printf '#!/bin/sh\n%s\n' "$2" >".git/hooks/$1"
  chmod u+x ".git/hooks/$1"
}

install_stub_lefthook() {
  stub_bin="$BATS_TEST_TMPDIR/stub-bin"
  mkdir -p "$stub_bin"
  cp "$BATS_TEST_DIRNAME/fixtures/stub-lefthook" "$stub_bin/lefthook"
  chmod u+x "$stub_bin/lefthook"
  export PATH="$stub_bin:$PATH"
  export STUB_LEFTHOOK_LOG="$BATS_TEST_TMPDIR/lefthook.log"
  export STUB_LEFTHOOK_STDIN_FILE="$BATS_TEST_TMPDIR/lefthook.stdin"
}

path_without_lefthook() {
  local filtered="" dir
  local old_ifs=$IFS
  IFS=:
  for dir in $PATH; do
    [ -n "$dir" ] || continue
    [ -x "$dir/lefthook" ] && continue
    filtered="${filtered:+$filtered:}$dir"
  done
  IFS=$old_ifs
  printf '%s' "$filtered"
}

setup_origin_remote() {
  git init --quiet --bare --initial-branch=master "$BATS_TEST_TMPDIR/origin.git"
  git commit --quiet --allow-empty -m "Add initial commit"
  git push --quiet "$BATS_TEST_TMPDIR/origin.git" master
  git remote add origin "$BATS_TEST_TMPDIR/origin.git"
  git fetch --quiet origin
}

@test "the folder holds a hook for each one git documents" {
  [ -x "$hooks/pre-commit" ]
  [ -x "$hooks/commit-msg" ]
  [ -x "$hooks/post-checkout" ]
  [ -x "$hooks/reference-transaction" ]
}

@test "a commit with no hooks of the repository's own succeeds" {
  run git commit --allow-empty -m one
  [ "$status" -eq 0 ]
}

@test "the repository's own pre-commit and commit-msg run" {
  own_hook pre-commit 'echo "own pre-commit"'
  own_hook commit-msg 'echo "own commit-msg: $(cat "$1")"'
  run git commit --allow-empty -m one
  [ "$status" -eq 0 ]
  [[ "$output" == *"own pre-commit"* ]]
  [[ "$output" == *"own commit-msg: one"* ]]
}

@test "a failing pre-commit of the repository's own fails the commit" {
  own_hook pre-commit 'exit 1'
  run git commit --allow-empty -m one
  [ "$status" -ne 0 ]
  run git rev-parse --verify --quiet HEAD
  [ "$status" -ne 0 ]
}

@test "a failing commit-msg of the repository's own fails the commit" {
  own_hook commit-msg 'exit 1'
  run git commit --allow-empty -m one
  [ "$status" -ne 0 ]
  run git rev-parse --verify --quiet HEAD
  [ "$status" -ne 0 ]
}

@test "a hook gets its stdin through the forward" {
  own_hook post-rewrite 'cat >rewritten'
  git commit --quiet --allow-empty -m one
  git commit --quiet --amend --allow-empty -m two
  [ -s rewritten ]
}

@test "the generated pre-push still guards the default branch" {
  git init --quiet --bare --initial-branch=master "$BATS_TEST_TMPDIR/origin.git"
  git commit --quiet --allow-empty -m one
  git push --quiet "$BATS_TEST_TMPDIR/origin.git" master
  git remote add origin "$BATS_TEST_TMPDIR/origin.git"
  git fetch --quiet origin
  git commit --quiet --amend --allow-empty -m rewritten
  run git push --force origin master
  [ "$status" -ne 0 ]
  [[ "$output" == *"refusing to rewrite master"* ]]
}

@test "git init prints nothing to stderr" {
  run --separate-stderr git init --quiet "$BATS_TEST_TMPDIR/fresh"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
}

@test "git init --bare prints nothing to stderr" {
  run --separate-stderr git init --quiet --bare "$BATS_TEST_TMPDIR/fresh.git"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
}

@test "git clone of a local repository prints nothing to stderr" {
  git commit --quiet --allow-empty -m one
  run --separate-stderr git clone --quiet "$BATS_TEST_TMPDIR/work" "$BATS_TEST_TMPDIR/clone"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  run --separate-stderr git clone --quiet --no-local "$BATS_TEST_TMPDIR/work" "$BATS_TEST_TMPDIR/copy"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
}

@test "lefthook.yml dispatches configured hooks with --no-auto-install and args" {
  install_stub_lefthook
  printf 'pre-commit:\n  commands:\n    lint:\n      run: true\ncommit-msg:\n  commands:\n    msg:\n      run: true\n' >lefthook.yml
  run git commit --allow-empty -m "Add lefthook config"
  [ "$status" -eq 0 ]
  [ -f "$STUB_LEFTHOOK_LOG" ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
  grep -Eq 'argv=run --no-auto-install commit-msg -- .+/COMMIT_EDITMSG\|active=1' "$STUB_LEFTHOOK_LOG"
  # Unconfigured hooks like reference-transaction must not spawn lefthook.
  ! grep -Fq 'reference-transaction' "$STUB_LEFTHOOK_LOG"
}

@test ".lefthook.yml dispatches post-rewrite with args and stdin" {
  install_stub_lefthook
  printf 'post-rewrite:\n  commands:\n    sync:\n      run: true\n' >.lefthook.yml
  git commit --quiet --allow-empty -m "Add initial commit"
  old_sha=$(git rev-parse HEAD)
  run git commit --allow-empty --amend -m "Amend initial commit"
  [ "$status" -eq 0 ]
  new_sha=$(git rev-parse HEAD)
  grep -Fq 'argv=run --no-auto-install post-rewrite -- amend|active=1' "$STUB_LEFTHOOK_LOG"
  grep -Fq "$old_sha $new_sha" "$STUB_LEFTHOOK_STDIN_FILE"
}

@test "lefthook.yml dispatches pre-push with args and stdin" {
  install_stub_lefthook
  setup_origin_remote
  printf 'pre-push:\n  commands:\n    check:\n      run: true\n' >lefthook.yml
  git commit --quiet --allow-empty -m "Add second commit"
  local_sha=$(git rev-parse HEAD)
  run git push origin master
  [ "$status" -eq 0 ]
  grep -Fq "argv=run --no-auto-install pre-push -- origin $BATS_TEST_TMPDIR/origin.git|active=1" "$STUB_LEFTHOOK_LOG"
  grep -Fq "refs/heads/master $local_sha refs/heads/master " "$STUB_LEFTHOOK_STDIN_FILE"
}

@test "all supported lefthook config filenames and LEFTHOOK_CONFIG dispatch" {
  install_stub_lefthook

  for cfg_and_body in \
    "lefthook.yaml|pre-commit:\n  commands:\n    a:\n      run: true\n" \
    ".lefthook.yaml|pre-commit:\n  commands:\n    a:\n      run: true\n" \
    "lefthook.toml|[pre-commit.commands.a]\nrun = \"true\"\n" \
    ".lefthook.toml|[pre-commit]\nparallel = true\n" \
    "lefthook.json|{\"pre-commit\": {\"commands\": {\"a\": {\"run\": \"true\"}}}}\n" \
    ".lefthook.json|{\"pre-commit\": {\"commands\": {\"a\": {\"run\": \"true\"}}}}\n" \
    ".config/lefthook.yml|pre-commit:\n  commands:\n    a:\n      run: true\n" \
    ".config/lefthook.json|{\"pre-commit\": {\"commands\": {\"a\": {\"run\": \"true\"}}}}\n" \
    "lefthook-local.yml|pre-commit:\n  commands:\n    a:\n      run: true\n"
  do
    cfg=${cfg_and_body%%|*}
    body=${cfg_and_body#*|}
    rm -f "$STUB_LEFTHOOK_LOG" lefthook.* .lefthook.* lefthook-local.* .lefthook-local.*
    rm -rf .config
    mkdir -p "$(dirname "$cfg")"
    printf '%b' "$body" >"$cfg"
    run git commit --allow-empty -m "Check $cfg"
    [ "$status" -eq 0 ]
    grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
  done

  rm -f "$STUB_LEFTHOOK_LOG" lefthook.* .lefthook.* lefthook-local.* .lefthook-local.*
  rm -rf .config
  mkdir -p custom
  printf 'pre-commit:\n  commands:\n    a:\n      run: true\n' >custom/hooks.yml
  run env LEFTHOOK_CONFIG=custom/hooks.yml git commit --allow-empty -m "Check custom config"
  [ "$status" -eq 0 ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
}

@test "extends config resolves hooks via lefthook dump and skips unconfigured hooks" {
  install_stub_lefthook
  printf 'extends:\n  - base.yml\n' >lefthook.yml
  printf 'pre-commit:\n  commands:\n    lint:\n      run: true\n' >"$BATS_TEST_TMPDIR/dumped.yml"
  export STUB_LEFTHOOK_DUMP_FILE="$BATS_TEST_TMPDIR/dumped.yml"
  run git commit --allow-empty -m "Check extended config"
  [ "$status" -eq 0 ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
  ! grep -Fq 'argv=run --no-auto-install reference-transaction' "$STUB_LEFTHOOK_LOG"
}

@test "failing lefthook run aborts commit" {
  install_stub_lefthook
  printf 'pre-commit:\n  commands:\n    fail:\n      run: false\n' >lefthook.yml
  export STUB_LEFTHOOK_FAIL_HOOK=pre-commit
  run git commit --allow-empty -m "Attempt failing commit"
  [ "$status" -ne 0 ]
  run git rev-parse --verify --quiet HEAD
  [ "$status" -ne 0 ]
}

@test "failing lefthook run aborts push" {
  install_stub_lefthook
  setup_origin_remote
  remote_before=$(git --git-dir="$BATS_TEST_TMPDIR/origin.git" rev-parse master)
  printf 'pre-push:\n  commands:\n    fail:\n      run: false\n' >lefthook.yml
  git commit --quiet --allow-empty -m "Add unpushed commit"
  export STUB_LEFTHOOK_FAIL_HOOK=pre-push
  run git push origin master
  [ "$status" -ne 0 ]
  remote_after=$(git --git-dir="$BATS_TEST_TMPDIR/origin.git" rev-parse master)
  [ "$remote_before" = "$remote_after" ]
}

@test "default-branch guard in pre-push blocks before lefthook run" {
  install_stub_lefthook
  setup_origin_remote
  printf 'pre-push:\n  commands:\n    check:\n      run: true\n' >lefthook.yml
  git commit --quiet --amend --allow-empty -m "Rewrite default branch"
  run git push --force origin master
  [ "$status" -ne 0 ]
  [[ "$output" == *"refusing to rewrite master"* ]]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]

  run git push origin :master
  [ "$status" -ne 0 ]
  [[ "$output" == *"refusing to delete master"* ]]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]
}

@test "LEFTHOOK=0 and LEFTHOOK=false exit 0 quietly without invoking lefthook" {
  install_stub_lefthook
  printf 'pre-commit:\n  commands:\n    fail:\n      run: false\n' >lefthook.yml
  export STUB_LEFTHOOK_EXIT=1
  run --separate-stderr env LEFTHOOK=0 git commit --quiet --allow-empty -m "Skip with zero"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]

  run --separate-stderr env LEFTHOOK=false git commit --quiet --allow-empty -m "Skip with false"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]
}

@test "missing lefthook binary exits 0 quietly even with lefthook.yml" {
  printf 'pre-commit:\n  commands:\n    lint:\n      run: true\n' >lefthook.yml
  clean_path=$(path_without_lefthook)
  run --separate-stderr env PATH="$clean_path" git commit --quiet --allow-empty -m "Commit without lefthook"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
}

@test "git init, git init --bare, and git clone with lefthook.yml print zero stderr" {
  install_stub_lefthook
  export STUB_LEFTHOOK_STDOUT="unexpected-lefthook-banner"
  printf 'pre-commit:\n  commands:\n    lint:\n      run: true\n' >lefthook.yml
  git add lefthook.yml
  git commit --quiet -m "Add lefthook config"
  rm -f "$STUB_LEFTHOOK_LOG"

  run --separate-stderr git init --quiet "$BATS_TEST_TMPDIR/fresh-lh"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]

  run --separate-stderr git init --quiet --bare "$BATS_TEST_TMPDIR/fresh-lh.git"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]

  # Clone from inside a repo containing lefthook.yml as well as from outside.
  run --separate-stderr git clone --quiet "$BATS_TEST_TMPDIR/work" "$BATS_TEST_TMPDIR/clone-inside"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]

  run --separate-stderr git -C "$BATS_TEST_TMPDIR" clone --quiet "$BATS_TEST_TMPDIR/work" "$BATS_TEST_TMPDIR/clone-outside"
  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]
}

@test "custom repository hook coexists with lefthook and both receive identical args and stdin" {
  install_stub_lefthook
  setup_origin_remote
  printf 'pre-push:\n  commands:\n    check:\n      run: true\n' >lefthook.yml
  own_stdin="$BATS_TEST_TMPDIR/own.stdin"
  own_args="$BATS_TEST_TMPDIR/own.args"
  own_hook pre-push "printf '%s\n' \"\$*\" >'$own_args'; cat >'$own_stdin'"

  git commit --quiet --allow-empty -m "Add coexisting push commit"
  run git push origin master
  [ "$status" -eq 0 ]
  [ "$(cat "$own_args")" = "origin $BATS_TEST_TMPDIR/origin.git" ]
  [ -s "$own_stdin" ]
  cmp -s "$own_stdin" "$STUB_LEFTHOOK_STDIN_FILE"
  grep -Fq "argv=run --no-auto-install pre-push -- origin $BATS_TEST_TMPDIR/origin.git|active=1" "$STUB_LEFTHOOK_LOG"

  # Failing custom repository hook stops before running lefthook.
  rm -f "$STUB_LEFTHOOK_LOG"
  own_hook pre-push 'exit 1'
  git commit --quiet --allow-empty -m "Add blocked push commit"
  run git push origin master
  [ "$status" -ne 0 ]
  [ ! -e "$STUB_LEFTHOOK_LOG" ]
}

@test "legacy lefthook stub in .git/hooks is deduplicated" {
  install_stub_lefthook
  printf 'pre-commit:\n  commands:\n    lint:\n      run: true\n' >lefthook.yml
  cp "$BATS_TEST_DIRNAME/fixtures/legacy-lefthook-stub" .git/hooks/pre-commit
  chmod u+wx .git/hooks/pre-commit

  run git commit --allow-empty -m "Commit with legacy call_lefthook stub"
  [ "$status" -eq 0 ]
  [ "$(wc -l <"$STUB_LEFTHOOK_LOG" | tr -d ' ')" -eq 1 ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"

  # Also deduplicate a minimal direct `lefthook run` stub.
  rm -f "$STUB_LEFTHOOK_LOG"
  own_hook pre-commit 'lefthook run pre-commit "$@"'
  run git commit --allow-empty -m "Commit with minimal lefthook stub"
  [ "$status" -eq 0 ]
  [ "$(wc -l <"$STUB_LEFTHOOK_LOG" | tr -d ' ')" -eq 1 ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
}

@test "re-entrancy guard prevents nested git commands inside lefthook from re-entering lefthook" {
  install_stub_lefthook
  git commit --quiet --allow-empty -m "Add base commit"
  printf 'pre-commit:\n  commands:\n    nested:\n      run: true\nreference-transaction:\n  commands:\n    reftx:\n      run: true\n' >lefthook.yml
  # Abort pre-commit after creating a tag so only the nested git command triggers reference-transaction.
  export STUB_LEFTHOOK_NESTED_CMD='git tag -f nested-tag HEAD'
  export STUB_LEFTHOOK_FAIL_HOOK=pre-commit

  run git commit --allow-empty -m "Commit with nested git tag"
  [ "$status" -ne 0 ]
  git rev-parse --verify --quiet refs/tags/nested-tag
  [ "$(wc -l <"$STUB_LEFTHOOK_LOG" | tr -d ' ')" -eq 1 ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
  ! grep -Fq 'reference-transaction' "$STUB_LEFTHOOK_LOG"
}

@test "linked git worktree dispatches lefthook using its own worktree config" {
  install_stub_lefthook
  git commit --quiet --allow-empty -m "Add root commit"
  git worktree add --quiet "$BATS_TEST_TMPDIR/wt" -b wt-branch
  printf 'pre-commit:\n  commands:\n    wt:\n      run: true\n' >"$BATS_TEST_TMPDIR/wt/lefthook.yml"
  run git -C "$BATS_TEST_TMPDIR/wt" commit --allow-empty -m "Commit in worktree"
  [ "$status" -eq 0 ]
  grep -Fq 'argv=run --no-auto-install pre-commit|active=1' "$STUB_LEFTHOOK_LOG"
}

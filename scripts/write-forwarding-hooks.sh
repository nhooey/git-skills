#!/usr/bin/env bash
# Writes the global `core.hooksPath` hooks folder:
# - `pre-commit`: runs `gitleaks git --staged` (`block` on staged secrets)
#   before forwarding to the repository's own `pre-commit` hook.
# - `commit-msg`: runs `git-marshal commit-msg "$1"` before forwarding to the
#   repository's own `commit-msg` hook.
# - `pre-push`: guards the remote default branch and runs `git-marshal pre-push`
#   before forwarding to the repository's own `pre-push` hook.
# - every other hook git documents: runs `forward-hook` with its name, so a
#   repository's own hooks still run.
#
# Usage: write-forwarding-hooks.sh <scripts> <out> [githooks-man-page] [bin-path]
#
# - scripts: the skill's scripts/ folder.
# - out: the folder to write, created if missing.
# - githooks-man-page: githooks(5), gzipped or not, whose HOOKS section
#   names one hook per subsection; by default the one of the git on PATH.
# - bin-path: optional colon-separated bin dirs prepended to PATH in
#   `pre-commit`, `commit-msg`, and `pre-push`.
#
# The flake's `git-push-force-safely-hooks` package runs it with the
# nixpkgs git's man page and the Nix store paths for `git-marshal` and `gitleaks`.
set -o errexit -o nounset -o pipefail

scripts=$1
out=$2
man_page=${3:-$(git --man-path)/man5/githooks.5.gz}
bin_path=${4:-}

names=$(
  gzip --decompress --stdout --force "$man_page" |
    sed -n '/^\.SH "HOOKS"/,/^\.SH /s/^\.SS "\(.*\)"$/\1/p' |
    sed 's/\\-/-/g'
)
if ! grep --quiet --line-regexp pre-push <<<"$names"; then
  echo "write-forwarding-hooks: no pre-push hook listed in $man_page" >&2
  exit 1
fi

inject_path() {
  local target=$1
  [ -n "$bin_path" ] || return 0
  {
    IFS= read -r shebang
    printf '%s\n' "$shebang"
    # shellcheck disable=SC2016 # the hook expands $PATH when it runs
    printf 'PATH=%s${PATH:+:$PATH}; export PATH\n' "$bin_path"
    cat
  } <"$target" >"$target.new"
  mv "$target.new" "$target"
}

mkdir -p "$out"
cp "$scripts/pre-push" "$scripts/forward-hook" "$out/"
inject_path "$out/pre-push"

while IFS= read -r name; do
  case "$name" in
  pre-push)
    continue
    ;;
  pre-commit)
    cat <<'EOF' >"$out/pre-commit"
#!/bin/sh
if command -v gitleaks >/dev/null 2>&1; then
  gitleaks git --staged --no-banner --redact || exit $?
fi
exec "$(dirname "$0")/forward-hook" pre-commit "$@"
EOF
    inject_path "$out/pre-commit"
    ;;
  commit-msg)
    cat <<'EOF' >"$out/commit-msg"
#!/bin/sh
if command -v git-marshal >/dev/null 2>&1 && git-marshal commit-msg --help >/dev/null 2>&1; then
  git-marshal commit-msg "$1" || exit $?
fi
exec "$(dirname "$0")/forward-hook" commit-msg "$@"
EOF
    inject_path "$out/commit-msg"
    ;;
  *)
    # shellcheck disable=SC2016 # the hook expands $0 and $@ when it runs
    printf '#!/bin/sh\nexec "$(dirname "$0")/forward-hook" %s "$@"\n' "$name" >"$out/$name"
    ;;
  esac
done <<<"$names"
chmod u+x,go+rx "$out"/*

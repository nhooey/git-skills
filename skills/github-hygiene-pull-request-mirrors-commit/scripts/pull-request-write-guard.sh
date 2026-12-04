#!/bin/sh
# PreToolUse hook for Bash: thin shim delegating to `git-marshal guard`.
set -u

payload=""
while IFS= read -r line; do
  payload="${payload}${line}
"
done
if [ -n "${line:-}" ]; then
  payload="${payload}${line}"
fi

# Fast-path exit on shell builtins alone for unrelated Bash calls.
case "$payload" in
*gh*" pr "* | *gh*" api "*) ;;
*) exit 0 ;;
esac

command -v git-marshal >/dev/null 2>&1 || exit 0
printf '%s' "$payload" | git-marshal guard || true

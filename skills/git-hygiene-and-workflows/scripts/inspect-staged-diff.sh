#!/usr/bin/env bash
# PreToolUse hook for Bash and run_command: scans staged added lines for
# leftover debug logging before `git commit`. Minimal shell prefilter here;
# payload parsing and scanning live in `inspect_staged_diff.py` (`python3 -I -S`).
set -u

payload=""
while IFS= read -r line; do
  payload="${payload}${line}
"
done
if [ -n "${line:-}" ]; then
  payload="${payload}${line}"
fi

# Fast-path exit on shell builtins alone for unrelated shell tool calls.
case "$payload" in
*git*commit*) ;;
*) exit 0 ;;
esac

case "$0" in
*/*) script_dir=$(cd "${0%/*}" && pwd) ;;
*) script_dir=$(pwd) ;;
esac
command -v python3 >/dev/null 2>&1 || exit 0
printf '%s' "$payload" | python3 -I -S "$script_dir/inspect_staged_diff.py"

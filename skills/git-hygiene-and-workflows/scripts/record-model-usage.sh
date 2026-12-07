#!/usr/bin/env bash
# Stop / SubagentStop hook: accumulates per-session assistant output_tokens
# by model from the hook's transcript into the shared git-marshal count file.
# Never blocks Claude Code from stopping (always exits 0).
set -u

script_dir=$(cd "$(dirname "$0")" && pwd)
command -v python3 >/dev/null 2>&1 || exit 0
python3 "$script_dir/record_model_usage.py" || true
exit 0

#!/usr/bin/env bash
# Checks that a built hooks plugin's write guard finds `git-marshal` with no
# PATH at all: run by this bash with an empty environment, it must deny
# `gh pr create --fill`, which it can only do by running `git-marshal guard`.
#
# Usage: check-hooks-plugin-marshal.sh <plugin-dir>
set -o errexit -o nounset -o pipefail

plugin=$1

decision=$(printf '%s' '{"tool_input":{"command":"gh pr create --fill"}}' |
  env -i "$BASH" "$plugin/scripts/pull-request-write-guard.sh")
case $decision in
*'"permissionDecision":"deny"'*) ;;
*)
  echo "check-hooks-plugin-marshal: the plugin's guard found no git-marshal: $decision" >&2
  exit 1
  ;;
esac

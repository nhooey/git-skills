#!/bin/sh
# PostToolUse hook for Bash: re-syncs an open pull request via `git-marshal`
# after `git push`, flags drift via `git-marshal check` after `git commit --amend`,
# and reminds the session once per pull request to arm `git-marshal watch`.
# Never blocks and always exits 0.
set -u
export GIT_OPTIONAL_LOCKS=0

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
*"git push"* | *"git commit"*"--amend"*) ;;
*) exit 0 ;;
esac

command -v jq >/dev/null 2>&1 || exit 0

outcome=$(printf '%s' "$payload" | jq -r '
  (.tool_response as $r
   | if ($r | type) != "object" then "ok"
     elif ($r.interrupted == true) then "failed"
     elif ((($r.exit_code // $r.exitCode // $r.returncode // 0) | tostring) != "0") then "failed"
     elif (($r.stderr // "") | test("\\[rejected\\]|\\[remote rejected\\]|error: failed to push")) then "failed"
     else "ok" end)
' 2>/dev/null) || exit 0
session_id=$(printf '%s' "$payload" | jq -r '.session_id // ""' 2>/dev/null) || exit 0
cwd=$(printf '%s' "$payload" | jq -r '.cwd // ""' 2>/dev/null) || exit 0
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""' 2>/dev/null) || exit 0

is_push=0
is_amend=0
case "$cmd" in *"git push"*) is_push=1 ;; esac
case "$cmd" in *"git commit"*"--amend"*) is_amend=1 ;; esac
[ "$is_push" -eq 1 ] || [ "$is_amend" -eq 1 ] || exit 0

[ -d "$cwd" ] || exit 0
cd "$cwd" || exit 0

branch=$(git symbolic-ref --short -q HEAD) || exit 0
[ -n "$branch" ] || exit 0

push_mode() {
  project_dir=${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}
  config_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
  sanitized=$(printf '%s' "$project_dir" | sed 's/[^A-Za-z0-9]/-/g')
  for file in \
    "$project_dir/.agents/skills/git-workflow-push-mode.preferences.md" \
    "$project_dir/.agents/skills/git-hygiene-and-workflows.preferences.md" \
    "$config_dir/skills/git-workflow-push-mode.preferences.md" \
    "$config_dir/skills/git-hygiene-and-workflows.preferences.md" \
    "$config_dir/projects/$sanitized/memory/push-workflow-mode.md"; do
    [ -f "$file" ] || continue
    value=$(awk '{
      l = tolower($0); gsub(/\*/, "", l)
      if (match(l, /^[ \t-]*(push[ -]+)?(workflow[ -]+)?mode[ \t]*:[ \t]*/)) {
        print substr(l, RLENGTH + 1); exit
      }
    }' "$file")
    if [ -n "$value" ]; then
      printf '%s\n' "$value"
      return
    fi
  done
}

if [ "$is_amend" -eq 0 ]; then
  default_branch=$(git symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null || true)
  default_branch=${default_branch#origin/}
  if [ -n "$default_branch" ] && [ "$branch" = "$default_branch" ]; then
    case "$(push_mode)" in
    1 | 1[!0-9]* | "mode 1"* | direct*) exit 0 ;;
    esac
  fi
fi

command -v gh >/dev/null 2>&1 || exit 0

pr=$(gh pr list --head "$branch" --state open \
  --json number,url --jq '.[0] // empty' 2>/dev/null)
[ -n "$pr" ] || exit 0

pr_num=$(printf '%s' "$pr" | jq -r '.number')
pr_url=$(printf '%s' "$pr" | jq -r '.url // ""')
repo=$(printf '%s' "$pr_url" | sed -nE 's|^https?://[^/]+/([^/]+/[^/]+)/pull/[0-9]+.*$|\1|p')
pr_label="#${pr_num}${repo:+ ($repo)}"

# --- Watcher reminder ---------------------------------------------------

reminder=""
if [ "$is_push" -eq 1 ] && [ "$outcome" = ok ]; then
  record_dir=${CLAUDE_PLUGIN_DATA:-${TMPDIR:-/tmp}/git-skills-hooks}/pull-request-watcher-reminders
  record=""
  if [ -n "$session_id" ]; then
    record="$record_dir/$(printf '%s' "$session_id" | tr -c 'A-Za-z0-9._-' '_')"
  fi
  key=${pr_url:-$branch#$pr_num}
  if [ -z "$record" ] || ! grep -qxF -- "$key" "$record" 2>/dev/null; then
    repo_flag=${repo:+ --repo $repo}
    reminder="Pull request ${pr_label} is open for branch \`${branch}\`, which was just pushed${pr_url:+: ${pr_url}}. Unless the user said otherwise, arm its watcher now as a background Monitor: \`git-marshal watch --pr ${pr_num}${repo_flag}\`, and react to its events as \`github-pull-requests\` says."
    if [ -n "$record" ] && mkdir -p "$record_dir" 2>/dev/null; then
      printf '%s\n' "$key" >>"$record"
      find "$record_dir" -type f -mtime +30 -delete 2>/dev/null || true
    fi
  fi
fi

# --- Sync check via git-marshal -----------------------------------------

sync_msg=""
if command -v git-marshal >/dev/null 2>&1; then
  if [ "$is_push" -eq 1 ] && [ "$outcome" = ok ]; then
    if [ -n "$repo" ]; then
      out=$(git-marshal sync --head "$branch" --repo "$repo" 2>&1)
      rc=$?
    else
      out=$(git-marshal sync --head "$branch" 2>&1)
      rc=$?
    fi
    case $rc in
    0)
      case "$out" in
      *"synced "*) sync_msg="Re-synced PR ${pr_label}'s title and body with the commits on \`${branch}\` via \`git-marshal sync\`." ;;
      esac
      case "$out" in
      *"linked stack: "*) sync_msg="${sync_msg:+$sync_msg }Linked PR ${pr_label} into a GitHub stack: ${out##*linked stack: }." ;;
      esac
      ;;
    3)
      sync_msg="PR ${pr_label}'s body holds text its commit message doesn't, so \`git-marshal sync\` did not overwrite it after this push. Fold that text into the commit message, push with --force-with-lease and run \`git-marshal sync\` again; text no longer true of the commits may be dropped once saved, with --dropped-text-saved.

${out}"
      ;;
    *)
      sync_msg="Syncing PR ${pr_label} with the commits on \`${branch}\` after this push failed (exit ${rc} from \`git-marshal sync\`):

${out}"
      ;;
    esac
  elif [ "$is_amend" -eq 1 ]; then
    if [ -n "$repo" ]; then
      if ! git-marshal check --quiet --head "$branch" --repo "$repo" >/dev/null 2>&1; then
        out=$(git-marshal check --head "$branch" --repo "$repo" 2>&1 || true)
        sync_msg="PR ${pr_label} on branch \`${branch}\` no longer matches its commits. Push, then re-sync it with \`git-marshal sync\`.

${out}"
      fi
    else
      if ! git-marshal check --quiet --head "$branch" >/dev/null 2>&1; then
        out=$(git-marshal check --head "$branch" 2>&1 || true)
        sync_msg="PR ${pr_label} on branch \`${branch}\` no longer matches its commits. Push, then re-sync it with \`git-marshal sync\`.

${out}"
      fi
    fi
  fi
fi

[ -n "$reminder" ] || [ -n "$sync_msg" ] || exit 0

jq -n --arg sync "$sync_msg" --arg reminder "$reminder" '
  (if $sync != "" then {systemMessage: $sync} else {} end)
  + (if $reminder != "" then
       {hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $reminder}}
     else {} end)
'
exit 0

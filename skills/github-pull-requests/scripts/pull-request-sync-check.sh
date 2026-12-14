#!/bin/sh
# PostToolUse hook for Bash and run_command: re-syncs an open pull request via
# `git-marshal` after `git push`, flags drift via `git-marshal check` after
# `git commit --amend`, and reminds the session once per pull request to arm
# `git-marshal watch` after `git push`, `git-marshal sync` (or `<cli> pr sync`),
# or `nix-flake-bump-cascade run` (or `<cli> bump run`) when pull requests are
# opened.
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

# Fast-path exit on shell builtins alone for unrelated shell tool calls.
case "$payload" in
*"git "*"push"* | *"git "*"commit"*"--amend"* | *"git-marshal"*"sync"* | *" pr sync"* | *"nix-flake-bump-cascade"*"run"* | *" bump run"*) ;;
*) exit 0 ;;
esac

command -v jq >/dev/null 2>&1 || exit 0

outcome=$(printf '%s' "$payload" | jq -r '
  if ((.error // "") | type) == "string" and (.error // "") != "" then "failed"
  else
    (.tool_response as $r
     | if ($r | type) != "object" then "ok"
       elif ($r.interrupted == true) then "failed"
       elif ((($r.exit_code // $r.exitCode // $r.returncode // 0) | tostring) != "0") then "failed"
       elif (($r.stderr // "") | test("\\[rejected\\]|\\[remote rejected\\]|error: failed to push")) then "failed"
       else "ok" end)
  end
' 2>/dev/null) || exit 0
session_id=$(printf '%s' "$payload" | jq -r '.session_id // .conversation_id // .conversationId // ""' 2>/dev/null) || exit 0
cwd=$(printf '%s' "$payload" | jq -r '.cwd // .working_directory // .tool_input.Cwd // (.workspacePaths[0] // "")' 2>/dev/null) || exit 0
cmd=$(printf '%s' "$payload" | jq -r '
  .tool_input.command
  // .tool_input.CommandLine
  // .toolCall.args.CommandLine
  // .toolCall.args.command
  // ""
' 2>/dev/null) || exit 0
harness=$(printf '%s' "$payload" | jq -r '
  if (.tool_name // .toolCall.name // "") == "run_command"
     or ((.tool_input | type) == "object" and (.tool_input | has("CommandLine")))
     or ((.toolCall | type) == "object" and ((.toolCall.args | type) == "object") and (.toolCall.args | has("CommandLine")))
  then "antigravity"
  else "claude-code"
  end
' 2>/dev/null) || exit 0

is_push=0
is_amend=0
is_sync=0
is_bump=0
case "$cmd" in
*"git push"* | *"git -C "*" push"*) is_push=1 ;;
esac
case "$cmd" in
*"git commit"*"--amend"* | *"git -C "*" commit"*"--amend"*) is_amend=1 ;;
esac
case "$cmd" in
*"git-marshal sync"* | *"git-marshal "*" sync"* | *" pr sync" | *" pr sync "*) is_sync=1 ;;
esac
case "$cmd" in
*"nix-flake-bump-cascade run"* | *"nix-flake-bump-cascade "*" run"* | *" bump run" | *" bump run "*) is_bump=1 ;;
esac
[ "$is_push" -eq 1 ] || [ "$is_amend" -eq 1 ] || [ "$is_sync" -eq 1 ] || [ "$is_bump" -eq 1 ] || exit 0

build_watcher_reminder() {
  entries=$1
  branch_name=$2
  reminder=""
  [ -n "$entries" ] || return 0

  record_dir=${CLAUDE_PLUGIN_DATA:-${PLUGIN_DATA:-${TMPDIR:-/tmp}/git-skills-hooks}}/pull-request-watcher-reminders
  record=""
  if [ -n "$session_id" ]; then
    record="$record_dir/$(printf '%s' "$session_id" | tr -c 'A-Za-z0-9._-' '_')"
  fi

  watch_flags=""
  pr_labels=""
  new_keys=""
  unreminded_count=0
  first_num=""
  first_repo=""
  first_url=""
  first_label=""

  while IFS='|' read -r entry_num entry_repo entry_url; do
    [ -n "$entry_num" ] || continue
    key=${entry_url:-$branch_name#$entry_num}
    if [ -n "$record" ] && grep -qxF -- "$key" "$record" 2>/dev/null; then
      continue
    fi
    spec=${entry_repo:+${entry_repo}#}${entry_num}
    label="#${entry_num}${entry_repo:+ ($entry_repo)}"
    watch_flags="${watch_flags} --pr ${spec}"
    pr_labels="${pr_labels:+$pr_labels, }${label}"
    new_keys="${new_keys}${key}
"
    unreminded_count=$((unreminded_count + 1))
    if [ "$unreminded_count" -eq 1 ]; then
      first_num=$entry_num
      first_repo=$entry_repo
      first_url=$entry_url
      first_label=$label
    fi
  done <<EOF
$entries
EOF

  [ "$unreminded_count" -gt 0 ] || return 0

  if [ -n "$record" ] && mkdir -p "$record_dir" 2>/dev/null; then
    printf '%s' "$new_keys" >>"$record"
    find "$record_dir" -type f -mtime +30 -delete 2>/dev/null || true
  fi

  if [ "$harness" = antigravity ]; then
    if [ "$unreminded_count" -eq 1 ]; then
      reminder="Pull request ${first_label} is open${branch_name:+ for branch \`${branch_name}\`}${first_url:+: ${first_url}}. Unless the user said otherwise, arm a single combined background \`run_command\` watcher (\`WaitMsBeforeAsync: 500\`, \`IsDaemon: false\`): \`git-marshal watch${watch_flags} --comment \"<PR title>\" --quiet-initial --exit-on-event\`, and react to its events as \`github-pull-requests\` says."
    else
      reminder="Open pull requests to watch: ${pr_labels}. Unless the user said otherwise, arm a single combined background \`run_command\` watcher (\`WaitMsBeforeAsync: 500\`, \`IsDaemon: false\`): \`git-marshal watch${watch_flags} --comment \"<PR title>\" --quiet-initial --exit-on-event\`, and react to its events as \`github-pull-requests\` says."
    fi
  else
    if [ "$unreminded_count" -eq 1 ]; then
      repo_flag=${first_repo:+ --repo $first_repo}
      action_verb="pushed"
      if [ "$is_push" -eq 0 ] && [ "$is_sync" -eq 1 ]; then
        action_verb="synced"
      elif [ "$is_push" -eq 0 ] && [ "$is_bump" -eq 1 ]; then
        action_verb="opened"
      fi
      if [ -n "$branch_name" ] && [ "$is_bump" -eq 0 ]; then
        reminder="Pull request ${first_label} is open for branch \`${branch_name}\`, which was just ${action_verb}${first_url:+: ${first_url}}. Unless the user said otherwise, arm its watcher now as a background Monitor: \`git-marshal watch --pr ${first_num}${repo_flag}\`, and react to its events as \`github-pull-requests\` says."
      else
        reminder="Pull request ${first_label} was just ${action_verb}${first_url:+: ${first_url}}. Unless the user said otherwise, arm its watcher now as a background Monitor: \`git-marshal watch --pr ${first_num}${repo_flag}\`, and react to its events as \`github-pull-requests\` says."
      fi
    else
      reminder="Open pull requests to watch: ${pr_labels}. Unless the user said otherwise, arm a single combined background Monitor: \`git-marshal watch${watch_flags}\`, and react to its events as \`github-pull-requests\` says."
    fi
  fi
}

emit_output() {
  [ -n "$reminder" ] || [ -n "$sync_msg" ] || exit 0
  jq -n --arg sync "$sync_msg" --arg reminder "$reminder" '
    (if $sync != "" then {systemMessage: $sync} else {} end)
    + (if $reminder != "" then
         {hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $reminder}}
       else {} end)
  '
  exit 0
}

reminder=""
sync_msg=""

# Extract PR URLs printed by `git-marshal sync`, `<cli> pr sync`,
# `nix-flake-bump-cascade run`, or `<cli> bump run`.
output_pr_entries=""
if [ "$outcome" = ok ] && { [ "$is_sync" -eq 1 ] || [ "$is_bump" -eq 1 ]; }; then
  output_pr_urls=$(printf '%s' "$payload" | jq -r '
    [
      (
        .tool_response as $r
        | if ($r | type) == "string" then $r
          elif ($r | type) == "object" then
            [($r.stdout // ""), ($r.output // ""), ($r.stderr // "")] | join("\n")
          else "" end
      )
      | scan("https?://[^/\\s\"'\''<>)]+/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+")
    ]
    | reduce .[] as $u ([]; if index($u) then . else . + [$u] end)
    | .[]
  ' 2>/dev/null) || output_pr_urls=""

  if [ -n "$output_pr_urls" ]; then
    while IFS= read -r url; do
      [ -n "$url" ] || continue
      entry_repo=$(printf '%s' "$url" | sed -nE 's|^https?://[^/]+/([^/]+/[^/]+)/pull/[0-9]+.*$|\1|p')
      entry_num=$(printf '%s' "$url" | sed -nE 's|^https?://[^/]+/[^/]+/[^/]+/pull/([0-9]+).*$|\1|p')
      [ -n "$entry_num" ] || continue
      output_pr_entries="${output_pr_entries}${entry_num}|${entry_repo}|${url}
"
    done <<EOF
$output_pr_urls
EOF
  fi
fi

# Bump runs only remind when PR URLs appear in the command output.
if [ "$is_bump" -eq 1 ] && [ "$is_push" -eq 0 ] && [ "$is_amend" -eq 0 ] && [ "$is_sync" -eq 0 ]; then
  [ -n "$output_pr_entries" ] || exit 0
  build_watcher_reminder "$output_pr_entries" ""
  emit_output
fi

# Sync commands with PR URLs in their output don't need a git/gh lookup.
if [ "$is_sync" -eq 1 ] && [ "$is_push" -eq 0 ] && [ "$is_amend" -eq 0 ] && [ -n "$output_pr_entries" ]; then
  build_watcher_reminder "$output_pr_entries" ""
  emit_output
fi

work_dir="$cwd"
case "$cmd" in
*"git -C "*)
  git_c_dir=$(printf '%s' "$cmd" | sed -nE 's|.*git -C ([^ ]+).*|\1|p' | tr -d "\"'")
  if [ -n "$git_c_dir" ] && [ -d "$git_c_dir" ]; then
    work_dir="$git_c_dir"
  fi
  ;;
esac

[ -d "$work_dir" ] || exit 0
cd "$work_dir" || exit 0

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

run_gh() {
  reason=$1
  shift
  if [ -n "${GH_TOKEN:-}" ] || [ -n "${GITHUB_TOKEN:-}" ]; then
    gh "$@"
  elif command -v git-marshal >/dev/null 2>&1; then
    effective_reason=${SECRETSPEC_REASON:-$reason}
    git-marshal auth exec --quiet --reason "$effective_reason" -- gh "$@"
  else
    gh "$@"
  fi
}

pr=$(run_gh "Look up open pull request for branch $branch" \
  pr list --head "$branch" --state open \
  --json number,url,body --jq '.[0] // empty' 2>/dev/null)
[ -n "$pr" ] || exit 0

pr_num=$(printf '%s' "$pr" | jq -r '.number')
pr_url=$(printf '%s' "$pr" | jq -r '.url // ""')
pr_no_footer=$(printf '%s' "$pr" | jq -r '
  (.body // "") | gsub("\r"; "") | split("\n") as $lines
  | ([range(0; $lines | length) | select($lines[.] | test("^\\[//\\]: # \\(pr-body:"))] | last) as $idx
  | if $idx == null then "false"
    elif ($lines[($idx + 1):] | map(gsub("^\\s+|\\s+$"; "")) | any(. != "")) then "false"
    else "true"
    end
' 2>/dev/null) || pr_no_footer="false"
repo=$(printf '%s' "$pr_url" | sed -nE 's|^https?://[^/]+/([^/]+/[^/]+)/pull/[0-9]+.*$|\1|p')
pr_label="#${pr_num}${repo:+ ($repo)}"

# --- Watcher reminder ---------------------------------------------------

if [ "$outcome" = ok ] && { [ "$is_push" -eq 1 ] || [ "$is_sync" -eq 1 ]; }; then
  build_watcher_reminder "${pr_num}|${repo}|${pr_url}" "$branch"
fi

# --- Sync check via git-marshal -----------------------------------------

if command -v git-marshal >/dev/null 2>&1; then
  if [ "$is_push" -eq 1 ] && [ "$outcome" = ok ]; then
    set -- sync --head "$branch"
    [ -n "$repo" ] && set -- "$@" --repo "$repo"
    [ "$pr_no_footer" = true ] && set -- "$@" --no-footer
    out=$(git-marshal "$@" 2>&1)
    rc=$?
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
    set -- check --head "$branch"
    [ -n "$repo" ] && set -- "$@" --repo "$repo"
    [ "$pr_no_footer" = true ] && set -- "$@" --no-footer
    if ! git-marshal "$@" --quiet >/dev/null 2>&1; then
      out=$(git-marshal "$@" 2>&1 || true)
      sync_msg="PR ${pr_label} on branch \`${branch}\` no longer matches its commits. Push, then re-sync it with \`git-marshal sync\`.

${out}"
    fi
  fi
fi

emit_output

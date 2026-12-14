"""PreToolUse hook helper: scan staged diff added lines for leftover debug logging.

Reads a Claude Code (`tool_input.command`) or Antigravity (`tool_input.CommandLine`)
PreToolUse JSON payload on stdin, inspects the diff about to be committed, and
emits a `remind` (default) or `block` hook response when debug logging is found.
Supports mode words `off`, `remind`, and `block` (with `deny` as a legacy alias).
"""

from __future__ import annotations

import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
from typing import Any, Mapping, Sequence

DEBUG_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("console.log/debug/trace/dir", re.compile(r"\bconsole\.(?:log|debug|trace|dir)\(")),
    ("debugger statement", re.compile(r"\bdebugger;")),
    ("Ruby debugger (binding.pry/byebug)", re.compile(r"\b(?:binding\.pry|byebug)\b")),
    ("Rust dbg! macro", re.compile(r"\bdbg!")),
    ("PHP var_dump", re.compile(r"\bvar_dump\(")),
    ("Python debugger (breakpoint/pdb)", re.compile(r"\b(?:breakpoint\(\)|pdb\.set_trace\()")),
)

MODE_ALIASES: Mapping[str, str] = {
    "off": "off",
    "remind": "remind",
    "block": "block",
    "deny": "block",
}

PREF_KEY_RE = re.compile(
    r"^[ \t-]*(?:inspect[ -]+staged[ -]+diff|debug[ -]+logging(?:[ -]+check)?)[ \t]*:[ \t]*(.+)$",
    re.IGNORECASE,
)

GIT_GLOBAL_OPTS_WITH_ARG: frozenset[str] = frozenset(
    {
        "-C",
        "-c",
        "--git-dir",
        "--work-tree",
        "--namespace",
        "--config-env",
        "--super-prefix",
    }
)


def extract_command(payload: Mapping[str, Any]) -> str:
    """Return the shell command string from Claude Code or Antigravity payloads."""
    tool_input = payload.get("tool_input")
    if isinstance(tool_input, Mapping):
        for key in ("command", "CommandLine"):
            value = tool_input.get(key)
            if isinstance(value, str) and value:
                return value
    tool_call = payload.get("toolCall")
    if isinstance(tool_call, Mapping):
        args = tool_call.get("args")
        if isinstance(args, Mapping):
            for key in ("CommandLine", "command"):
                value = args.get(key)
                if isinstance(value, str) and value:
                    return value
    return ""


def extract_cwd(payload: Mapping[str, Any]) -> str:
    """Return the working directory from Claude Code or Antigravity payloads."""
    for key in ("cwd", "working_directory"):
        value = payload.get(key)
        if isinstance(value, str) and value:
            return value
    tool_input = payload.get("tool_input")
    if isinstance(tool_input, Mapping):
        value = tool_input.get("Cwd")
        if isinstance(value, str) and value:
            return value
    workspace_paths = payload.get("workspacePaths")
    if isinstance(workspace_paths, list) and workspace_paths:
        first = workspace_paths[0]
        if isinstance(first, str) and first:
            return first
    return ""


def split_shell_segments(command: str) -> tuple[tuple[str, ...], ...]:
    """Split a shell command into token segments separated by control operators."""
    try:
        lexer = shlex.shlex(command, posix=True)
        lexer.whitespace_split = True
        lexer.commenters = "#"
        tokens = list(lexer)
    except ValueError:
        tokens = command.split()

    segments: list[tuple[str, ...]] = []
    current: list[str] = []
    for token in tokens:
        if token in {"&&", "||", ";", "|"}:
            if current:
                segments.append(tuple(current))
                current = []
        else:
            current.append(token)
    if current:
        segments.append(tuple(current))
    return tuple(segments)


def parse_git_commit(tokens: Sequence[str]) -> tuple[tuple[str, ...], bool] | None:
    """If tokens invoke `git commit` (not `--help`), return (c_dirs, stage_all)."""
    idx = 0
    while idx < len(tokens) and ("=" in tokens[idx] and not tokens[idx].startswith("-")):
        idx += 1
    if idx < len(tokens) and tokens[idx] in {"command", "env"}:
        idx += 1
        while idx < len(tokens) and ("=" in tokens[idx] and not tokens[idx].startswith("-")):
            idx += 1
    if idx >= len(tokens):
        return None
    if pathlib.PurePosixPath(tokens[idx]).name != "git":
        return None
    idx += 1

    c_dirs: list[str] = []
    while idx < len(tokens) and tokens[idx].startswith("-"):
        tok = tokens[idx]
        if tok == "-C" and idx + 1 < len(tokens):
            c_dirs.append(tokens[idx + 1])
            idx += 2
        elif tok.startswith("-C") and len(tok) > 2:
            c_dirs.append(tok[2:])
            idx += 1
        elif tok in GIT_GLOBAL_OPTS_WITH_ARG and idx + 1 < len(tokens):
            idx += 2
        else:
            idx += 1

    if idx >= len(tokens) or tokens[idx] != "commit":
        return None

    commit_args = tokens[idx + 1 :]
    stage_all = False
    for arg in commit_args:
        if arg == "--":
            break
        if arg in {"-h", "--help"}:
            return None
        if arg == "--all":
            stage_all = True
        elif arg.startswith("-") and not arg.startswith("--") and "a" in arg[1:]:
            stage_all = True

    return (tuple(c_dirs), stage_all)


def find_git_commit(command: str) -> tuple[tuple[str, ...], bool] | None:
    """Find the first `git commit` invocation in a possibly chained shell command."""
    for segment in split_shell_segments(command):
        parsed = parse_git_commit(segment)
        if parsed is not None:
            return parsed
    return None


def normalize_mode(raw: str | None) -> str | None:
    """Normalize a mode string to `off`, `remind`, or `block` (`deny` -> `block`)."""
    if raw is None:
        return None
    cleaned = raw.strip().strip("`*_\"'").lower()
    first = cleaned.split()[0] if cleaned else ""
    return MODE_ALIASES.get(first)


def parse_mode_from_text(text: str) -> str | None:
    """Extract the hook mode from a preferences markdown file's text."""
    for line in text.splitlines():
        normalized = line.replace("*", "").replace("`", "")
        match = PREF_KEY_RE.match(normalized)
        if match:
            mode = normalize_mode(match.group(1))
            if mode is not None:
                return mode
    return None


def resolve_mode(
    env: Mapping[str, str],
    pref_files: Sequence[pathlib.Path],
) -> str:
    """Resolve effective mode (`off`, `remind`, `block`), defaulting to `remind`."""
    env_mode = normalize_mode(env.get("GIT_SKILLS_INSPECT_STAGED_DIFF_MODE"))
    if env_mode is not None:
        return env_mode
    for path in pref_files:
        if path.is_file():
            try:
                mode = parse_mode_from_text(path.read_text(encoding="utf-8"))
            except OSError:
                continue
            if mode is not None:
                return mode
    return "remind"


def scan_added_lines(diff_text: str) -> tuple[str, ...]:
    """Scan unified diff added lines for leftover debug logging."""
    added = tuple(
        line[1:]
        for line in diff_text.splitlines()
        if line.startswith("+") and not line.startswith("+++")
    )
    if not added:
        return ()
    joined = "\n".join(added)
    return tuple(label for label, pattern in DEBUG_PATTERNS if pattern.search(joined))


def format_message(findings: Sequence[str], mode: str) -> str:
    """Build the human-readable hook message for the detected debug logging."""
    bullets = "\n".join(f"  - {item}" for item in findings)
    tail = (
        "Remove the debug logging before committing, or switch `Inspect staged diff` to `remind` or `off`."
        if mode == "block"
        else "Review `git diff --cached` (or `git diff HEAD` for `-a`) and remove any leftover debug logging."
    )
    return (
        "`git-hygiene-and-workflows`: the staged diff for this commit contains leftover debug logging:\n\n"
        f"{bullets}\n\n"
        f"{tail}"
    )


def build_response(findings: Sequence[str], mode: str) -> dict[str, Any] | None:
    """Build the PreToolUse JSON output object for `remind` or `block` mode."""
    if not findings or mode == "off":
        return None
    message = format_message(findings, mode)
    if mode == "block":
        return {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": message,
            }
        }
    return {
        "systemMessage": message,
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "additionalContext": message,
        },
    }


def resolve_repo_dir(base_cwd: str, c_dirs: Sequence[str]) -> pathlib.Path:
    """Resolve the effective git working directory from cwd and `-C` flags."""
    current = pathlib.Path(base_cwd) if base_cwd else pathlib.Path.cwd()
    for part in c_dirs:
        candidate = pathlib.Path(part)
        current = candidate if candidate.is_absolute() else current / candidate
    return current


def run_git_diff(repo_dir: pathlib.Path, stage_all: bool, env: Mapping[str, str]) -> str:
    """Run `git diff --cached` (or `git diff HEAD` for `-a`) with optional locks off."""
    git_env = dict(env)
    git_env["GIT_OPTIONAL_LOCKS"] = "0"
    args = ["git", "diff", "HEAD"] if stage_all else ["git", "diff", "--cached"]
    try:
        completed = subprocess.run(
            args,
            cwd=str(repo_dir),
            env=git_env,
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError:
        return ""
    return completed.stdout if completed.returncode == 0 else ""


def preference_paths(repo_dir: pathlib.Path, env: Mapping[str, str]) -> tuple[pathlib.Path, ...]:
    """Return project and user preference file paths in precedence order."""
    paths: list[pathlib.Path] = []
    project_dir = env.get("CLAUDE_PROJECT_DIR")
    if project_dir:
        paths.append(
            pathlib.Path(project_dir)
            / ".agents"
            / "skills"
            / "git-hygiene-and-workflows.preferences.md"
        )
    paths.append(repo_dir / ".agents" / "skills" / "git-hygiene-and-workflows.preferences.md")
    if env.get("HOME"):
        paths.append(
            pathlib.Path(env["HOME"])
            / ".agents"
            / "skills"
            / "git-hygiene-and-workflows.preferences.md"
        )
    config_dir = env.get("CLAUDE_CONFIG_DIR")
    if config_dir:
        paths.append(pathlib.Path(config_dir) / "skills" / "git-hygiene-and-workflows.preferences.md")
    elif env.get("HOME"):
        paths.append(
            pathlib.Path(env["HOME"])
            / ".claude"
            / "skills"
            / "git-hygiene-and-workflows.preferences.md"
        )
    return tuple(paths)


def main() -> int:
    raw = sys.stdin.read()
    if not raw.strip():
        return 0
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError:
        return 0
    if not isinstance(payload, Mapping):
        return 0

    command = extract_command(payload)
    parsed = find_git_commit(command)
    if parsed is None:
        return 0

    c_dirs, stage_all = parsed
    repo_dir = resolve_repo_dir(extract_cwd(payload), c_dirs)
    if not repo_dir.is_dir():
        return 0

    mode = resolve_mode(os.environ, preference_paths(repo_dir, os.environ))
    if mode == "off":
        return 0

    diff_text = run_git_diff(repo_dir, stage_all, os.environ)
    findings = scan_added_lines(diff_text)
    response = build_response(findings, mode)
    if response is not None:
        sys.stdout.write(json.dumps(response) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Tests for inspect_staged_diff.py and inspect-staged-diff.sh (PreToolUse hook)."""

from __future__ import annotations

import json
import os
import pathlib
import shutil
import subprocess
import sys

import pytest

from skill_scripts import REPO, load_script, scripts_dir

inspect = load_script("git-hygiene-and-workflows", "inspect_staged_diff.py")
SCRIPTS = scripts_dir("git-hygiene-and-workflows")
HOOK = SCRIPTS / "inspect-staged-diff.sh"
FIXTURES = pathlib.Path(__file__).resolve().parent / "fixtures"


def load_payload(fixture_name: str, cwd: pathlib.Path) -> str:
    template = (FIXTURES / fixture_name).read_text(encoding="utf-8")
    return template.replace("__CWD__", str(cwd))


def init_repo_with_staged(tmp_path: pathlib.Path, fixture_name: str) -> pathlib.Path:
    repo = tmp_path / "repo"
    repo.mkdir()
    subprocess.run(["git", "init", "--quiet", "--initial-branch=master"], cwd=repo, check=True)
    subprocess.run(["git", "config", "user.name", "Test"], cwd=repo, check=True)
    subprocess.run(["git", "config", "user.email", "test@example.com"], cwd=repo, check=True)
    shutil.copy2(FIXTURES / fixture_name, repo / fixture_name)
    subprocess.run(["git", "add", fixture_name], cwd=repo, check=True)
    return repo


def run_hook(
    hook_path: pathlib.Path,
    payload: str,
    env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    bash_bin = shutil.which("bash") or "/bin/bash"
    return subprocess.run(
        [bash_bin, str(hook_path)],
        input=payload,
        text=True,
        capture_output=True,
        env=env,
        check=False,
    )


def test_normalize_mode_accepts_canonical_and_legacy_deny() -> None:
    assert inspect.normalize_mode("off") == "off"
    assert inspect.normalize_mode("remind") == "remind"
    assert inspect.normalize_mode("block") == "block"
    assert inspect.normalize_mode("deny") == "block"
    assert inspect.normalize_mode("`DENY`") == "block"
    assert inspect.normalize_mode("unknown") is None


def test_find_git_commit_handles_global_flags_and_help() -> None:
    assert inspect.find_git_commit("git commit -m 'Add'") == ((), False)
    assert inspect.find_git_commit("git -C sub/repo commit -am 'Add'") == (("sub/repo",), True)
    assert inspect.find_git_commit("git commit --help") is None
    assert inspect.find_git_commit("git status && git log") is None


def test_extract_cwd_handles_claude_and_antigravity_keys() -> None:
    assert inspect.extract_cwd({"cwd": "/repo/a"}) == "/repo/a"
    assert inspect.extract_cwd({"working_directory": "/repo/b"}) == "/repo/b"
    assert inspect.extract_cwd({"tool_input": {"Cwd": "/repo/c"}}) == "/repo/c"
    assert inspect.extract_cwd({"workspacePaths": ["/repo/d"]}) == "/repo/d"


@pytest.mark.parametrize(
    "payload_fixture",
    ["claude_commit_payload.json", "antigravity_commit_payload.json"],
)
def test_staged_debug_log_emits_pretooluse_remind(
    tmp_path: pathlib.Path,
    payload_fixture: str,
) -> None:
    repo = init_repo_with_staged(tmp_path, "debug_log.js")
    env = {
        **os.environ,
        "CLAUDE_CONFIG_DIR": str(tmp_path / "no-config"),
        "CLAUDE_PROJECT_DIR": str(tmp_path / "no-project"),
    }
    result = run_hook(HOOK, load_payload(payload_fixture, repo), env=env)
    assert result.returncode == 0
    data = json.loads(result.stdout)
    assert "console.log" in data["systemMessage"]
    hook_out = data["hookSpecificOutput"]
    assert hook_out["hookEventName"] == "PreToolUse"
    assert "console.log" in hook_out["additionalContext"]
    assert "permissionDecision" not in hook_out


@pytest.mark.parametrize(
    "payload_fixture",
    ["claude_commit_payload.json", "antigravity_commit_payload.json"],
)
def test_clean_staged_diff_is_silent(
    tmp_path: pathlib.Path,
    payload_fixture: str,
) -> None:
    repo = init_repo_with_staged(tmp_path, "clean.js")
    env = {
        **os.environ,
        "CLAUDE_CONFIG_DIR": str(tmp_path / "no-config"),
        "CLAUDE_PROJECT_DIR": str(tmp_path / "no-project"),
    }
    result = run_hook(HOOK, load_payload(payload_fixture, repo), env=env)
    assert result.returncode == 0
    assert result.stdout == ""


@pytest.mark.parametrize(
    "payload_fixture",
    ["claude_unrelated_payload.json", "antigravity_unrelated_payload.json"],
)
def test_unrelated_command_is_silent(
    tmp_path: pathlib.Path,
    payload_fixture: str,
) -> None:
    result = run_hook(HOOK, load_payload(payload_fixture, tmp_path))
    assert result.returncode == 0
    assert result.stdout == ""


@pytest.mark.parametrize(
    ("prefs_fixture", "expect_decision"),
    [
        ("prefs_mode_off.md", None),
        ("prefs_mode_block.md", "deny"),
        ("prefs_mode_deny.md", "deny"),
    ],
)
def test_mode_preferences_off_block_and_legacy_deny(
    tmp_path: pathlib.Path,
    prefs_fixture: str,
    expect_decision: str | None,
) -> None:
    repo = init_repo_with_staged(tmp_path, "debug_log.js")
    prefs_dir = repo / ".agents" / "skills"
    prefs_dir.mkdir(parents=True)
    shutil.copy2(FIXTURES / prefs_fixture, prefs_dir / "git-hygiene-and-workflows.preferences.md")
    env = {
        **os.environ,
        "CLAUDE_CONFIG_DIR": str(tmp_path / "no-config"),
        "CLAUDE_PROJECT_DIR": str(repo),
    }
    result = run_hook(HOOK, load_payload("claude_commit_payload.json", repo), env=env)
    assert result.returncode == 0
    if expect_decision is None:
        assert result.stdout == ""
    else:
        data = json.loads(result.stdout)
        hook_out = data["hookSpecificOutput"]
        assert hook_out["hookEventName"] == "PreToolUse"
        assert hook_out["permissionDecision"] == expect_decision
        assert "console.log" in hook_out["permissionDecisionReason"]


def test_wrapped_hook_detects_debug_log_with_empty_path(tmp_path: pathlib.Path) -> None:
    repo = init_repo_with_staged(tmp_path, "debug_log.js")
    files_dir = tmp_path / "files"
    plugin_dir = tmp_path / "plugin"
    files_dir.mkdir()
    plugin_dir.mkdir()
    shutil.copy2(HOOK, files_dir / "inspect-staged-diff.sh")
    shutil.copy2(SCRIPTS / "inspect_staged_diff.py", files_dir / "inspect_staged_diff.py")

    git_bin = shutil.which("git")
    assert git_bin is not None
    bin_path = os.pathsep.join(
        dict.fromkeys([str(pathlib.Path(sys.executable).parent), str(pathlib.Path(git_bin).parent)])
    )

    subprocess.run(
        [
            shutil.which("bash") or "/bin/bash",
            str(REPO / "scripts" / "copy-hook-scripts.sh"),
            str(files_dir),
            bin_path,
        ],
        cwd=plugin_dir,
        check=True,
    )

    wrapped_hook = plugin_dir / "scripts" / "inspect-staged-diff.sh"
    result = run_hook(wrapped_hook, load_payload("antigravity_commit_payload.json", repo), env={})
    assert result.returncode == 0
    data = json.loads(result.stdout)
    assert data["hookSpecificOutput"]["hookEventName"] == "PreToolUse"
    assert "console.log" in data["hookSpecificOutput"]["additionalContext"]

"""Tests for git-guard.sh prefilter triggers, empty PATH, and preferences.defaults.md schemas."""

from __future__ import annotations

import json
import os
import pathlib
import shutil
import subprocess
import sys

import pytest

from skill_scripts import REPO, SKILLS, scripts_dir

HOOK = scripts_dir("github-pull-requests") / "git-guard.sh"
FIXTURES = pathlib.Path(__file__).resolve().parent / "fixtures"


def install_stub_marshal(bin_dir: pathlib.Path) -> pathlib.Path:
    bin_dir.mkdir(parents=True, exist_ok=True)
    target = bin_dir / "git-marshal"
    shutil.copy2(FIXTURES / "stub-git-marshal-guard", target)
    target.chmod(0o755)
    return target


def run_guard(
    hook_path: pathlib.Path,
    fixture_name: str,
    env: dict[str, str],
) -> subprocess.CompletedProcess[str]:
    payload = (FIXTURES / fixture_name).read_text(encoding="utf-8")
    bash_bin = shutil.which("bash") or "/bin/bash"
    return subprocess.run(
        [bash_bin, str(hook_path)],
        input=payload,
        text=True,
        capture_output=True,
        env=env,
        check=False,
    )


@pytest.mark.parametrize(
    "fixture_name",
    [
        "payload_git_push.json",
        "payload_git_switch.json",
        "payload_git_checkout.json",
        "payload_git_restore.json",
        "payload_git_branch.json",
        "payload_git_worktree.json",
        "payload_gh_pr_create.json",
    ],
)
def test_prefilter_forwards_matching_commands_to_git_marshal_guard(
    tmp_path: pathlib.Path,
    fixture_name: str,
) -> None:
    stub_bin = tmp_path / "bin"
    install_stub_marshal(stub_bin)
    env = {
        **os.environ,
        "PATH": os.pathsep.join([str(stub_bin), os.environ.get("PATH", "")]),
    }
    result = run_guard(HOOK, fixture_name, env=env)
    assert result.returncode == 0
    data = json.loads(result.stdout)
    assert data["guard_invoked"] is True


@pytest.mark.parametrize(
    "fixture_name",
    [
        "payload_unrelated_claude.json",
        "payload_unrelated_antigravity.json",
    ],
)
def test_prefilter_skips_unrelated_commands_silently(
    tmp_path: pathlib.Path,
    fixture_name: str,
) -> None:
    stub_bin = tmp_path / "bin"
    install_stub_marshal(stub_bin)
    env = {
        **os.environ,
        "PATH": os.pathsep.join([str(stub_bin), os.environ.get("PATH", "")]),
    }
    result = run_guard(HOOK, fixture_name, env=env)
    assert result.returncode == 0
    assert result.stdout == ""


def test_wrapped_git_guard_finds_git_marshal_with_empty_path(tmp_path: pathlib.Path) -> None:
    stub_bin = tmp_path / "stub-bin"
    install_stub_marshal(stub_bin)

    files_dir = tmp_path / "files"
    plugin_dir = tmp_path / "plugin"
    files_dir.mkdir()
    plugin_dir.mkdir()
    shutil.copy2(HOOK, files_dir / "git-guard.sh")

    bin_path = os.pathsep.join(
        dict.fromkeys([str(stub_bin), str(pathlib.Path(sys.executable).parent)])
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

    wrapped = plugin_dir / "scripts" / "git-guard.sh"
    result = run_guard(wrapped, "payload_git_switch.json", env={})
    assert result.returncode == 0
    data = json.loads(result.stdout)
    assert data["guard_invoked"] is True


def test_preferences_defaults_schemas_present_and_complete() -> None:
    git_hygiene_defaults = (SKILLS / "git-hygiene-and-workflows" / "preferences.defaults.md").read_text(
        encoding="utf-8"
    )
    for expected in (
        "Push mode:",
        "Conventional commits:",
        "Inspect staged diff:",
        "`off` | `remind` | `block`",
    ):
        assert expected in git_hygiene_defaults

    github_pr_defaults = (SKILLS / "github-pull-requests" / "preferences.defaults.md").read_text(
        encoding="utf-8"
    )
    for expected in (
        "Write guard:",
        "`remind`",
        "`off` | `remind` | `block`",
    ):
        assert expected in github_pr_defaults

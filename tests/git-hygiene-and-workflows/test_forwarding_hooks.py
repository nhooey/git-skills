"""Tests for write-forwarding-hooks.sh: gitleaks pre-commit and git-marshal hooks."""

from __future__ import annotations

import os
import pathlib
import shutil
import subprocess

from skill_scripts import REPO, scripts_dir

FIXTURES = pathlib.Path(__file__).resolve().parent / "fixtures"
SCRIPTS = scripts_dir("git-hygiene-and-workflows")
WRITE_HOOKS = REPO / "scripts" / "write-forwarding-hooks.sh"


def generate_hooks(
    hooks_dir: pathlib.Path,
    bin_path: str = "",
) -> None:
    args = [
        shutil.which("bash") or "/bin/bash",
        str(WRITE_HOOKS),
        str(SCRIPTS),
        str(hooks_dir),
    ]
    if bin_path:
        man_path = subprocess.run(
            ["git", "--man-path"],
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()
        args.extend([f"{man_path}/man5/githooks.5.gz", bin_path])
    subprocess.run(args, check=True)


def init_repo(repo: pathlib.Path, hooks_dir: pathlib.Path, gitconfig: pathlib.Path) -> dict[str, str]:
    env = {
        **os.environ,
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_CONFIG_GLOBAL": str(gitconfig),
    }
    subprocess.run(["git", "config", "--global", "user.name", "Test"], env=env, check=True)
    subprocess.run(
        ["git", "config", "--global", "user.email", "test@example.com"], env=env, check=True
    )
    subprocess.run(
        ["git", "config", "--global", "core.hooksPath", str(hooks_dir)], env=env, check=True
    )
    subprocess.run(["git", "init", "--quiet", "--initial-branch=master", str(repo)], env=env, check=True)
    return env


def install_stub_marshal(bin_dir: pathlib.Path) -> pathlib.Path:
    bin_dir.mkdir(parents=True, exist_ok=True)
    target = bin_dir / "git-marshal"
    shutil.copy2(FIXTURES / "stub-git-marshal", target)
    target.chmod(0o755)
    return target


def test_pre_commit_blocks_staged_secret_with_gitleaks_and_allows_clean(
    tmp_path: pathlib.Path,
) -> None:
    gitleaks_bin = shutil.which("gitleaks")
    assert gitleaks_bin is not None, "gitleaks must be on PATH"

    hooks_dir = tmp_path / "hooks"
    generate_hooks(hooks_dir, bin_path=str(pathlib.Path(gitleaks_bin).parent))

    repo = tmp_path / "repo"
    env = init_repo(repo, hooks_dir, tmp_path / "gitconfig")

    # Stage a fake PEM private key -> pre-commit must block via gitleaks.
    shutil.copy2(FIXTURES / "staged_secret.pem", repo / "staged_secret.pem")
    subprocess.run(["git", "add", "staged_secret.pem"], cwd=repo, env=env, check=True)
    blocked = subprocess.run(
        ["git", "commit", "-m", "Add secret fixture"],
        cwd=repo,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert blocked.returncode != 0
    head_check = subprocess.run(
        ["git", "rev-parse", "--verify", "--quiet", "HEAD"],
        cwd=repo,
        env=env,
        capture_output=True,
        check=False,
    )
    assert head_check.returncode != 0

    # Unstage secret, stage clean file -> pre-commit succeeds.
    subprocess.run(["git", "rm", "--cached", "--quiet", "staged_secret.pem"], cwd=repo, env=env, check=True)
    shutil.copy2(FIXTURES / "clean.js", repo / "clean.js")
    subprocess.run(["git", "add", "clean.js"], cwd=repo, env=env, check=True)
    allowed = subprocess.run(
        ["git", "commit", "-m", "Add clean helper"],
        cwd=repo,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert allowed.returncode == 0, allowed.stderr


def test_pre_commit_finds_gitleaks_when_not_on_caller_path(tmp_path: pathlib.Path) -> None:
    gitleaks_bin = shutil.which("gitleaks")
    git_bin = shutil.which("git")
    assert gitleaks_bin is not None
    assert git_bin is not None

    hooks_dir = tmp_path / "hooks"
    generate_hooks(hooks_dir, bin_path=str(pathlib.Path(gitleaks_bin).parent))

    repo = tmp_path / "repo"
    env = init_repo(repo, hooks_dir, tmp_path / "gitconfig")
    shutil.copy2(FIXTURES / "staged_secret.pem", repo / "staged_secret.pem")
    subprocess.run(["git", "add", "staged_secret.pem"], cwd=repo, env=env, check=True)

    # Run git with a minimal PATH that excludes gitleaks' directory.
    minimal_env = {
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_CONFIG_GLOBAL": str(tmp_path / "gitconfig"),
        "PATH": f"{pathlib.Path(git_bin).parent}:/usr/bin:/bin",
    }
    blocked = subprocess.run(
        [git_bin, "commit", "-m", "Attempt secret commit"],
        cwd=repo,
        env=minimal_env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert blocked.returncode != 0


def test_commit_msg_runs_git_marshal_before_forwarding(tmp_path: pathlib.Path) -> None:
    stub_bin = tmp_path / "stub-bin"
    install_stub_marshal(stub_bin)

    hooks_dir = tmp_path / "hooks"
    generate_hooks(hooks_dir, bin_path=str(stub_bin))

    repo = tmp_path / "repo"
    env = init_repo(repo, hooks_dir, tmp_path / "gitconfig")
    log_file = tmp_path / "hook.log"
    env["STUB_LOG"] = str(log_file)

    own_hook = repo / ".git" / "hooks" / "commit-msg"
    shutil.copy2(FIXTURES / "own-commit-msg", own_hook)
    own_hook.chmod(0o755)

    # Rejected commit message stops before forwarding to repository hook.
    rejected = subprocess.run(
        ["git", "commit", "--allow-empty", "-m", "REJECT bad subject."],
        cwd=repo,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert rejected.returncode != 0
    assert log_file.read_text(encoding="utf-8").splitlines() == [
        "git-marshal commit-msg: REJECT bad subject."
    ]

    # Accepted commit message runs git-marshal first, then forwards.
    log_file.unlink()
    accepted = subprocess.run(
        ["git", "commit", "--allow-empty", "-m", "Add commit-msg check"],
        cwd=repo,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert accepted.returncode == 0, accepted.stderr
    assert log_file.read_text(encoding="utf-8").splitlines() == [
        "git-marshal commit-msg: Add commit-msg check",
        "own commit-msg: Add commit-msg check",
    ]


def test_pre_push_runs_git_marshal_before_forwarding(tmp_path: pathlib.Path) -> None:
    stub_bin = tmp_path / "stub-bin"
    install_stub_marshal(stub_bin)

    hooks_dir = tmp_path / "hooks"
    generate_hooks(hooks_dir, bin_path=str(stub_bin))

    origin = tmp_path / "origin.git"
    repo = tmp_path / "repo"
    env = init_repo(repo, hooks_dir, tmp_path / "gitconfig")
    subprocess.run(["git", "init", "--quiet", "--bare", "--initial-branch=master", str(origin)], env=env, check=True)
    subprocess.run(["git", "remote", "add", "origin", str(origin)], cwd=repo, env=env, check=True)
    subprocess.run(["git", "commit", "--quiet", "--allow-empty", "-m", "Initial commit"], cwd=repo, env=env, check=True)

    own_hook = repo / ".git" / "hooks" / "pre-push"
    shutil.copy2(FIXTURES / "own-pre-push", own_hook)
    own_hook.chmod(0o755)

    log_file = tmp_path / "push.log"
    env["STUB_LOG"] = str(log_file)

    pushed = subprocess.run(
        ["git", "push", "origin", "master"],
        cwd=repo,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert pushed.returncode == 0, pushed.stderr
    lines = log_file.read_text(encoding="utf-8").splitlines()
    assert len(lines) == 2
    assert lines[0].startswith("git-marshal pre-push: origin ")
    assert lines[1] == "own pre-push: origin"

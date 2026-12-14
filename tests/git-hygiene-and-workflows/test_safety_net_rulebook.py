"""Verify the CC Safety Net v1 rulebook and all of its test fixtures."""

from __future__ import annotations

import json
import shlex
from typing import Any, Mapping, Sequence

from skill_scripts import REPO

RULEBOOK_PATH = REPO / ".cc-safety-net" / "rules" / "git-avoid-sweeping-operations" / "rulebook.json"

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


def expand_arg(token: str) -> tuple[str, ...]:
    """Expand combined short options (`-fd` -> `('-fd', '-f', '-d')`)."""
    if token.startswith("-") and not token.startswith("--") and len(token) > 2:
        return (token, *(f"-{ch}" for ch in token[1:]))
    return (token,)


def parse_git_command(command: str) -> tuple[str, str, tuple[str, ...]] | None:
    """Parse a git command, skipping global options like `-C <dir>` and `-c k=v`."""
    tokens = shlex.split(command)
    if not tokens:
        return None
    cmd = tokens[0]
    idx = 1
    if cmd == "git":
        while idx < len(tokens) and tokens[idx].startswith("-"):
            tok = tokens[idx]
            if tok in GIT_GLOBAL_OPTS_WITH_ARG and idx + 1 < len(tokens):
                idx += 2
            else:
                idx += 1
    if idx >= len(tokens):
        return None
    subcommand = tokens[idx]
    raw_args = tokens[idx + 1 :]
    expanded = tuple(item for tok in raw_args for item in expand_arg(tok))
    return (cmd, subcommand, expanded)


def matching_rules(
    rules: Sequence[Mapping[str, Any]],
    command: str,
) -> tuple[str, ...]:
    """Return names of all version-1 rules matching `command`."""
    parsed = parse_git_command(command)
    if parsed is None:
        return ()
    cmd, subcommand, expanded_args = parsed
    arg_set = set(expanded_args)
    return tuple(
        rule["name"]
        for rule in rules
        if rule["command"] == cmd
        and rule["subcommand"] == subcommand
        and any(blocked in arg_set for blocked in rule["block_args"])
    )


SHADOWED_BUILTIN_RULES: frozenset[str] = frozenset(
    {
        "checkout-sweep",
        "reset-hard",
        "clean-force",
    }
)


def test_rulebook_structure_and_no_builtin_shadowing() -> None:
    data = json.loads(RULEBOOK_PATH.read_text(encoding="utf-8"))
    assert data["rulebook_version"] == 1
    rule_names = {rule["name"] for rule in data["rules"]}

    assert rule_names.isdisjoint(SHADOWED_BUILTIN_RULES)

    covered_rules = {
        case["rule"] for case in data["tests"] if case["expect"] == "blocked"
    }
    assert rule_names == covered_rules


def test_all_rulebook_fixtures_pass() -> None:
    data = json.loads(RULEBOOK_PATH.read_text(encoding="utf-8"))
    rules = data["rules"]
    tests = data["tests"]
    assert tests

    for case in tests:
        matched = matching_rules(rules, case["command"])
        if case["expect"] == "blocked":
            assert case["rule"] in matched, (
                f"Expected `{case['command']}` to be blocked by `{case['rule']}`, got {matched}"
            )
        else:
            assert matched == (), (
                f"Expected `{case['command']}` to be allowed, but matched {matched}"
            )

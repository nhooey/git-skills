"""Tests for the Stop/SubagentStop per-session model usage counter hook."""

from __future__ import annotations

import json
import os
from pathlib import Path
import subprocess
from types import MappingProxyType

from skill_scripts import load_script, scripts_dir

mod = load_script("git-hygiene-and-workflows", "record_model_usage.py")
HOOK_SH = scripts_dir("git-hygiene-and-workflows") / "record-model-usage.sh"


def _assistant_line(model: object, output_tokens: object) -> str:
    return (
        json.dumps(
            {
                "type": "assistant",
                "message": {
                    "model": model,
                    "usage": {"input_tokens": 100, "output_tokens": output_tokens},
                },
            }
        )
        + "\n"
    )


def _user_line(text: str) -> str:
    return json.dumps({"type": "user", "message": {"role": "user", "content": text}}) + "\n"


def _run_hook(
    payload: str,
    counts_dir: Path,
    extra_env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    env = {
        **os.environ,
        "GIT_MARSHAL_MODEL_COUNTS_DIR": str(counts_dir),
        **(extra_env or {}),
    }
    return subprocess.run(
        ["bash", str(HOOK_SH)],
        input=payload,
        text=True,
        capture_output=True,
        env=env,
        check=False,
    )


# --- Pure core tests --------------------------------------------------------


def test_parse_hook_input_stop_and_subagent_stop() -> None:
    stop_payload = json.dumps(
        {
            "hook_event_name": "Stop",
            "session_id": "sess-1",
            "transcript_path": "/tmp/main.jsonl",
            "agent_transcript_path": "/tmp/should-ignore.jsonl",
        }
    )
    assert mod.parse_hook_input(stop_payload) == mod.HookInput(
        session_id="sess-1", transcript_path="/tmp/main.jsonl"
    )

    sub_payload = json.dumps(
        {
            "hook_event_name": "SubagentStop",
            "session_id": "sess-1",
            "transcript_path": "/tmp/main.jsonl",
            "agent_transcript_path": "/tmp/sub-1.jsonl",
        }
    )
    assert mod.parse_hook_input(sub_payload) == mod.HookInput(
        session_id="sess-1", transcript_path="/tmp/sub-1.jsonl"
    )

    sub_fallback = json.dumps(
        {
            "hook_event_name": "SubagentStop",
            "session_id": "sess-1",
            "transcript_path": "/tmp/main.jsonl",
        }
    )
    assert mod.parse_hook_input(sub_fallback) == mod.HookInput(
        session_id="sess-1", transcript_path="/tmp/main.jsonl"
    )


def test_parse_hook_input_env_fallback_and_validation() -> None:
    payload = json.dumps({"transcript_path": "/tmp/main.jsonl"})
    assert mod.parse_hook_input(payload, env_session_id="env-sess") == mod.HookInput(
        session_id="env-sess", transcript_path="/tmp/main.jsonl"
    )

    for bad_id in ("", "../escape", "a/b", "a\\b", "foo..bar"):
        bad_payload = json.dumps(
            {"session_id": bad_id, "transcript_path": "/tmp/main.jsonl"}
        )
        assert mod.parse_hook_input(bad_payload) is None

    assert mod.parse_hook_input("") is None
    assert mod.parse_hook_input("{not json") is None
    assert mod.parse_hook_input("[]") is None


def test_resolve_counts_dir_precedence() -> None:
    home = Path("/tmp/tester")
    assert mod.resolve_counts_dir(
        {"GIT_MARSHAL_MODEL_COUNTS_DIR": "/custom/counts", "XDG_STATE_HOME": "/xdg"},
        home,
    ) == Path("/custom/counts")
    assert mod.resolve_counts_dir({"XDG_STATE_HOME": "/xdg"}, home) == Path(
        "/xdg/git-marshal/model-counts"
    )
    assert mod.resolve_counts_dir({}, home) == Path(
        "/tmp/tester/.local/state/git-marshal/model-counts"
    )


def test_scan_transcript_bytes_skips_invalid_and_partial_trailing_line() -> None:
    complete = (
        _user_line("hello")
        + _assistant_line("claude-opus-4-6", 120)
        + _assistant_line("<synthetic>", 500)
        + _assistant_line(None, 50)
        + _assistant_line("", 50)
        + _assistant_line("claude-sonnet-4-6", 0)
        + _assistant_line("claude-sonnet-4-6", True)
        + _assistant_line("claude-sonnet-4-6", 80)
    ).encode("utf-8")
    partial = b'{"type":"assistant","message":{"model":"claude-opus-4-6"'

    scan = mod.scan_transcript_bytes(complete + partial, start_offset=0)
    assert scan.deltas == MappingProxyType(
        {"claude-opus-4-6": 120, "claude-sonnet-4-6": 80}
    )
    assert scan.new_offset == len(complete)


# --- Shell / I/O integration tests ------------------------------------------


def test_two_models_summed_accurately(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"
    transcript = tmp_path / "main.jsonl"
    transcript.write_text(
        _user_line("prompt")
        + _assistant_line("claude-opus-4-6", 1000)
        + _assistant_line("claude-sonnet-4-6", 250)
        + _assistant_line("claude-opus-4-6", 450),
        encoding="utf-8",
    )

    payload = json.dumps(
        {
            "hook_event_name": "Stop",
            "session_id": "session-two-models",
            "transcript_path": str(transcript),
        }
    )
    result = _run_hook(payload, counts_dir)
    assert result.returncode == 0
    assert result.stdout == ""

    data = json.loads((counts_dir / "session-two-models.json").read_text("utf-8"))
    assert data == {
        "version": 1,
        "harness": "claude-code",
        "session_id": "session-two-models",
        "models": {
            "claude-opus-4-6": 1450,
            "claude-sonnet-4-6": 250,
        },
        "transcripts": {
            str(transcript): transcript.stat().st_size,
        },
    }


def test_repeated_run_idempotent_and_incremental_append(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"
    transcript = tmp_path / "main.jsonl"
    transcript.write_text(_assistant_line("claude-opus-4-6", 300), encoding="utf-8")

    payload = json.dumps(
        {
            "hook_event_name": "Stop",
            "session_id": "session-inc",
            "transcript_path": str(transcript),
        }
    )
    assert _run_hook(payload, counts_dir).returncode == 0
    assert _run_hook(payload, counts_dir).returncode == 0

    count_file = counts_dir / "session-inc.json"
    first = json.loads(count_file.read_text("utf-8"))
    assert first["models"] == {"claude-opus-4-6": 300}

    with open(transcript, "a", encoding="utf-8") as fh:
        fh.write(_assistant_line("claude-opus-4-6", 125))
        fh.write(_assistant_line("claude-haiku-4-5-20251001", 75))

    assert _run_hook(payload, counts_dir).returncode == 0
    second = json.loads(count_file.read_text("utf-8"))
    assert second["models"] == {
        "claude-haiku-4-5-20251001": 75,
        "claude-opus-4-6": 425,
    }
    assert second["transcripts"][str(transcript)] == transcript.stat().st_size


def test_truncated_transcript_resets_offset(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"
    transcript = tmp_path / "main.jsonl"
    transcript.write_text(
        _assistant_line("claude-opus-4-6", 100) + _assistant_line("claude-opus-4-6", 200),
        encoding="utf-8",
    )
    payload = json.dumps(
        {
            "hook_event_name": "Stop",
            "session_id": "session-trunc",
            "transcript_path": str(transcript),
        }
    )
    assert _run_hook(payload, counts_dir).returncode == 0

    # Replace transcript with a shorter file so size < recorded offset.
    transcript.write_text(_assistant_line("claude-sonnet-4-6", 50), encoding="utf-8")
    assert _run_hook(payload, counts_dir).returncode == 0

    data = json.loads((counts_dir / "session-trunc.json").read_text("utf-8"))
    assert data["models"] == {
        "claude-opus-4-6": 300,
        "claude-sonnet-4-6": 50,
    }
    assert data["transcripts"][str(transcript)] == transcript.stat().st_size


def test_skips_synthetic_null_empty_and_zero_tokens(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"
    transcript = tmp_path / "main.jsonl"
    transcript.write_text(
        _assistant_line("<synthetic>", 999)
        + _assistant_line(None, 500)
        + _assistant_line("", 400)
        + _assistant_line("claude-sonnet-4-6", 0)
        + _assistant_line("claude-opus-4-6", 600),
        encoding="utf-8",
    )
    payload = json.dumps(
        {
            "hook_event_name": "Stop",
            "session_id": "session-filter",
            "transcript_path": str(transcript),
        }
    )
    assert _run_hook(payload, counts_dir).returncode == 0
    data = json.loads((counts_dir / "session-filter.json").read_text("utf-8"))
    assert data["models"] == {"claude-opus-4-6": 600}


def test_subagent_stop_adds_into_same_session_count_file(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"
    main_transcript = tmp_path / "main.jsonl"
    sub_transcript = tmp_path / "sub-agent.jsonl"
    main_transcript.write_text(_assistant_line("claude-opus-4-6", 2000), encoding="utf-8")
    sub_transcript.write_text(_assistant_line("claude-sonnet-4-6", 750), encoding="utf-8")

    stop_payload = json.dumps(
        {
            "hook_event_name": "Stop",
            "session_id": "shared-sess",
            "transcript_path": str(main_transcript),
        }
    )
    sub_payload = json.dumps(
        {
            "hook_event_name": "SubagentStop",
            "session_id": "shared-sess",
            "transcript_path": str(main_transcript),
            "agent_transcript_path": str(sub_transcript),
        }
    )
    assert _run_hook(stop_payload, counts_dir).returncode == 0
    assert _run_hook(sub_payload, counts_dir).returncode == 0

    data = json.loads((counts_dir / "shared-sess.json").read_text("utf-8"))
    assert data["models"] == {
        "claude-opus-4-6": 2000,
        "claude-sonnet-4-6": 750,
    }
    assert data["transcripts"] == {
        str(main_transcript): main_transcript.stat().st_size,
        str(sub_transcript): sub_transcript.stat().st_size,
    }


def test_concurrent_runs_preserve_all_counts(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"
    worker_count = 8
    tokens_per_worker = 125
    env = {**os.environ, "GIT_MARSHAL_MODEL_COUNTS_DIR": str(counts_dir)}

    def write_transcript(idx: int) -> Path:
        tpath = tmp_path / f"sub-{idx}.jsonl"
        tpath.write_text(
            _assistant_line("claude-sonnet-4-6", tokens_per_worker)
            + _assistant_line("claude-opus-4-6", idx + 1),
            encoding="utf-8",
        )
        return tpath

    def spawn_worker(tpath: Path) -> subprocess.Popen[str]:
        payload = json.dumps(
            {
                "hook_event_name": "SubagentStop",
                "session_id": "concurrent-sess",
                "agent_transcript_path": str(tpath),
            }
        )
        proc = subprocess.Popen(
            ["bash", str(HOOK_SH)],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            env=env,
        )
        assert proc.stdin is not None
        proc.stdin.write(payload)
        proc.stdin.close()
        return proc

    transcripts = tuple(write_transcript(idx) for idx in range(worker_count))
    procs = tuple(spawn_worker(tpath) for tpath in transcripts)

    for proc in procs:
        stdout, stderr = proc.communicate(timeout=30)
        assert proc.returncode == 0, stderr
        assert stdout == ""

    data = json.loads((counts_dir / "concurrent-sess.json").read_text("utf-8"))
    expected_opus = sum(range(1, worker_count + 1))
    assert data["models"] == {
        "claude-opus-4-6": expected_opus,
        "claude-sonnet-4-6": worker_count * tokens_per_worker,
    }
    assert len(data["transcripts"]) == worker_count


def test_malformed_or_missing_input_exits_zero_without_writing(tmp_path: Path) -> None:
    counts_dir = tmp_path / "counts"

    for payload in (
        "",
        "not json",
        json.dumps({"session_id": "../escape", "transcript_path": "/nonexistent"}),
        json.dumps({"session_id": "valid", "transcript_path": str(tmp_path / "missing.jsonl")}),
    ):
        res = _run_hook(payload, counts_dir)
        assert res.returncode == 0
        assert res.stdout == ""

    assert not counts_dir.exists() or not list(counts_dir.glob("*.json"))

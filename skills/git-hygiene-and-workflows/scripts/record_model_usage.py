#!/usr/bin/env python3
"""Accumulate per-session assistant output tokens by model from a transcript.

Invoked by Claude Code `Stop` and `SubagentStop` hooks through
`record-model-usage.sh`. Reads a hook JSON payload from stdin, scans only the
unread tail of the hook's transcript JSONL file, and atomically updates the
shared `git-marshal` model-counts JSON file under an exclusive file lock.
"""

from __future__ import annotations

from collections.abc import Mapping
from dataclasses import dataclass
import fcntl
from functools import reduce
import json
import os
from pathlib import Path
import sys
import tempfile
from types import MappingProxyType

SCHEMA_VERSION = 1
HARNESS_NAME = "claude-code"
SYNTHETIC_MODEL = "<synthetic>"


@dataclass(frozen=True, slots=True)
class HookInput:
    """Validated hook parameters extracted from stdin and environment."""

    session_id: str
    transcript_path: str


@dataclass(frozen=True, slots=True)
class ScanResult:
    """Token deltas and new byte offset from scanning unread transcript bytes."""

    deltas: Mapping[str, int]
    new_offset: int


@dataclass(frozen=True, slots=True)
class CountState:
    """In-memory representation of a session's model-counts JSON file."""

    version: int
    harness: str
    session_id: str
    models: Mapping[str, int]
    transcripts: Mapping[str, int]


def is_valid_session_id(session_id: str) -> bool:
    """Return True when session_id is safe as a single filename stem."""
    if not session_id or not isinstance(session_id, str):
        return False
    if "/" in session_id or "\\" in session_id or "\x00" in session_id:
        return False
    if ".." in session_id:
        return False
    return True


def _non_empty_str(value: object) -> str:
    return value if isinstance(value, str) and value else ""


def parse_hook_input(raw_stdin: str, env_session_id: str = "") -> HookInput | None:
    """Extract session_id and transcript_path from a Claude Code hook payload."""
    if not raw_stdin.strip():
        return None
    try:
        payload = json.loads(raw_stdin)
    except (json.JSONDecodeError, ValueError):
        return None
    if not isinstance(payload, dict):
        return None

    session_id = _non_empty_str(payload.get("session_id")) or _non_empty_str(
        env_session_id
    )
    if not is_valid_session_id(session_id):
        return None

    hook_event = _non_empty_str(payload.get("hook_event_name"))
    agent_transcript = _non_empty_str(payload.get("agent_transcript_path"))
    main_transcript = _non_empty_str(payload.get("transcript_path"))

    transcript_path = (
        main_transcript
        if hook_event == "Stop"
        else (agent_transcript or main_transcript)
    )
    if not transcript_path:
        return None

    return HookInput(session_id=session_id, transcript_path=transcript_path)


def resolve_counts_dir(env: Mapping[str, str], home: Path) -> Path:
    """Resolve the shared git-marshal model-counts directory."""
    explicit = _non_empty_str(env.get("GIT_MARSHAL_MODEL_COUNTS_DIR"))
    if explicit:
        return Path(explicit)
    xdg_state = _non_empty_str(env.get("XDG_STATE_HOME"))
    state_root = Path(xdg_state) if xdg_state else home / ".local" / "state"
    return state_root / "git-marshal" / "model-counts"


def _is_positive_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool) and value > 0


def _is_non_negative_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def extract_entry_usage(entry: object) -> tuple[str, int] | None:
    """Return (model, output_tokens) for a countable assistant JSONL entry."""
    if not isinstance(entry, dict) or entry.get("type") != "assistant":
        return None
    message = entry.get("message")
    if not isinstance(message, dict):
        return None
    model = message.get("model")
    if not isinstance(model, str) or not model or model == SYNTHETIC_MODEL:
        return None
    usage = message.get("usage")
    if not isinstance(usage, dict):
        return None
    output_tokens = usage.get("output_tokens")
    if not _is_positive_int(output_tokens):
        return None
    return (model, output_tokens)


def _accumulate_delta(
    acc: Mapping[str, int], item: tuple[str, int]
) -> Mapping[str, int]:
    model, tokens = item
    return MappingProxyType({**acc, model: acc.get(model, 0) + tokens})


def scan_transcript_bytes(data: bytes, start_offset: int) -> ScanResult:
    """Scan JSONL bytes starting at start_offset and return deltas + new offset.

    Lines terminated by a newline always advance the offset (malformed complete
    lines are skipped). An unterminated trailing line is counted only if it
    parses as valid JSON; an incomplete trailing fragment stops before advancing
    so the next run re-reads it once flushed.
    """
    raw_lines = data.splitlines(keepends=True)

    def step(
        acc: tuple[tuple[tuple[str, int], ...], int, bool], raw_line: bytes
    ) -> tuple[tuple[tuple[str, int], ...], int, bool]:
        items, offset, stopped = acc
        if stopped:
            return acc
        ends_with_newline = raw_line.endswith(b"\n")
        try:
            parsed = json.loads(raw_line.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError, ValueError):
            if ends_with_newline:
                return (items, offset + len(raw_line), False)
            return (items, offset, True)
        usage = extract_entry_usage(parsed)
        next_items = (*items, usage) if usage is not None else items
        return (next_items, offset + len(raw_line), False)

    collected_items, new_offset, _ = reduce(
        step, raw_lines, ((), start_offset, False)
    )
    deltas = reduce(_accumulate_delta, collected_items, MappingProxyType({}))
    return ScanResult(deltas=deltas, new_offset=new_offset)


def empty_count_state(session_id: str) -> CountState:
    """Return a fresh CountState for session_id."""
    return CountState(
        version=SCHEMA_VERSION,
        harness=HARNESS_NAME,
        session_id=session_id,
        models=MappingProxyType({}),
        transcripts=MappingProxyType({}),
    )


def parse_count_state(raw_text: str, session_id: str) -> CountState:
    """Parse an existing count file, falling back to an empty state if corrupt."""
    if not raw_text.strip():
        return empty_count_state(session_id)
    try:
        data = json.loads(raw_text)
    except (json.JSONDecodeError, ValueError):
        return empty_count_state(session_id)
    if not isinstance(data, dict):
        return empty_count_state(session_id)

    raw_models = data.get("models")
    models = (
        MappingProxyType(
            {
                k: v
                for k, v in raw_models.items()
                if isinstance(k, str)
                and k
                and k != SYNTHETIC_MODEL
                and _is_positive_int(v)
            }
        )
        if isinstance(raw_models, dict)
        else MappingProxyType({})
    )

    raw_transcripts = data.get("transcripts")
    transcripts = (
        MappingProxyType(
            {
                k: v
                for k, v in raw_transcripts.items()
                if isinstance(k, str) and k and _is_non_negative_int(v)
            }
        )
        if isinstance(raw_transcripts, dict)
        else MappingProxyType({})
    )

    return CountState(
        version=SCHEMA_VERSION,
        harness=HARNESS_NAME,
        session_id=session_id,
        models=models,
        transcripts=transcripts,
    )


def merge_counts(
    state: CountState, transcript_path: str, scan: ScanResult
) -> CountState:
    """Return a new CountState with scan deltas and updated transcript offset."""
    merged_models = reduce(
        _accumulate_delta, scan.deltas.items(), state.models
    )
    merged_transcripts = MappingProxyType(
        {**state.transcripts, transcript_path: scan.new_offset}
    )
    return CountState(
        version=SCHEMA_VERSION,
        harness=HARNESS_NAME,
        session_id=state.session_id,
        models=merged_models,
        transcripts=merged_transcripts,
    )


def serialize_count_state(state: CountState) -> str:
    """Serialize CountState to canonical JSON with a trailing newline."""
    payload = {
        "version": state.version,
        "harness": state.harness,
        "session_id": state.session_id,
        "models": dict(sorted(state.models.items())),
        "transcripts": dict(sorted(state.transcripts.items())),
    }
    return json.dumps(payload, indent=2, sort_keys=False) + "\n"


def _atomic_write_text(target: Path, content: str) -> None:
    tmp_path: str | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=target.parent,
            prefix=f".{target.name}.",
            suffix=".tmp",
            delete=False,
        ) as tmp_file:
            tmp_path = tmp_file.name
            tmp_file.write(content)
            tmp_file.flush()
            os.fsync(tmp_file.fileno())
        os.replace(tmp_path, target)
    except Exception:
        if tmp_path is not None:
            try:
                os.unlink(tmp_path)
            except OSError:
                pass
        raise


def record_transcript_usage(hook_input: HookInput, counts_dir: Path) -> None:
    """Lock, read, incrementally scan the transcript, and atomically write."""
    transcript_file = Path(hook_input.transcript_path)
    if not transcript_file.is_file():
        return

    counts_dir.mkdir(parents=True, exist_ok=True)
    lock_path = counts_dir / f"{hook_input.session_id}.lock"
    count_path = counts_dir / f"{hook_input.session_id}.json"

    with open(lock_path, "a+", encoding="utf-8") as lock_file:
        fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX)
        existing_exists = count_path.is_file()
        existing_text = (
            count_path.read_text(encoding="utf-8", errors="replace")
            if existing_exists
            else ""
        )
        state = parse_count_state(existing_text, hook_input.session_id)

        recorded_offset = state.transcripts.get(hook_input.transcript_path, 0)
        file_size = transcript_file.stat().st_size
        start_offset = 0 if file_size < recorded_offset else recorded_offset

        with open(transcript_file, "rb") as tf:
            tf.seek(start_offset)
            unread_bytes = tf.read()

        scan = scan_transcript_bytes(unread_bytes, start_offset)
        updated = merge_counts(state, hook_input.transcript_path, scan)

        if existing_exists and updated == state:
            return

        _atomic_write_text(count_path, serialize_count_state(updated))


def main() -> int:
    """CLI entrypoint for Stop and SubagentStop hooks."""
    try:
        raw_stdin = sys.stdin.read()
        hook_input = parse_hook_input(
            raw_stdin, env_session_id=os.environ.get("CLAUDE_SESSION_ID", "")
        )
        if hook_input is None:
            return 0
        counts_dir = resolve_counts_dir(os.environ, Path.home())
        record_transcript_usage(hook_input, counts_dir)
    except Exception:
        return 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

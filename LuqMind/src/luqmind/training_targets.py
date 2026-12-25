from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import json
import hashlib
import time

TARGET_PARAMETERS = 4_000_000_000_000
TARGET_TOKENS = 2_000_000_000_000


@dataclass(frozen=True)
class TrainingRecord:
    run_id: str
    checkpoint: str
    checkpoint_sha256: str
    parameters: int
    tokens_processed: int
    dataset_sha256: str
    started_unix: int
    completed_unix: int
    validation_passed: bool

    def validate(self) -> None:
        if not self.run_id or not self.checkpoint or not self.dataset_sha256:
            raise ValueError("run, checkpoint, and dataset identifiers are required")
        if self.parameters < 1 or self.tokens_processed < 1:
            raise ValueError("parameter and token counts must be positive")
        if len(self.checkpoint_sha256) != 64 or len(self.dataset_sha256) != 64:
            raise ValueError("SHA-256 digests must contain 64 hexadecimal characters")
        int(self.checkpoint_sha256, 16)
        int(self.dataset_sha256, 16)
        if self.completed_unix < self.started_unix:
            raise ValueError("completion precedes start")
        if not self.validation_passed:
            raise ValueError("unvalidated runs cannot enter the verified ledger")


def sha256_file(path: str | Path) -> str:
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def append_verified_record(path: str | Path, record: TrainingRecord) -> None:
    record.validate()
    checkpoint = Path(record.checkpoint)
    if not checkpoint.is_file():
        raise FileNotFoundError(checkpoint)
    if sha256_file(checkpoint) != record.checkpoint_sha256:
        raise ValueError("checkpoint digest mismatch")
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    entry = {
        "run_id": record.run_id,
        "checkpoint": str(checkpoint),
        "checkpoint_sha256": record.checkpoint_sha256,
        "parameters": record.parameters,
        "tokens_processed": record.tokens_processed,
        "dataset_sha256": record.dataset_sha256,
        "started_unix": record.started_unix,
        "completed_unix": record.completed_unix,
        "recorded_unix": int(time.time()),
        "validation_passed": record.validation_passed,
    }
    with target.open("a", encoding="utf-8") as stream:
        stream.write(json.dumps(entry, sort_keys=True) + "\n")


def verified_totals(path: str | Path) -> dict[str, int | bool]:
    total_tokens = 0
    maximum_parameters = 0
    runs = 0
    ledger = Path(path)
    if ledger.exists():
        with ledger.open("r", encoding="utf-8") as stream:
            for line in stream:
                if not line.strip():
                    continue
                item = json.loads(line)
                checkpoint = Path(item["checkpoint"])
                if not checkpoint.is_file() or sha256_file(checkpoint) != item["checkpoint_sha256"]:
                    raise ValueError("ledger contains a missing or modified checkpoint")
                total_tokens += int(item["tokens_processed"])
                maximum_parameters = max(maximum_parameters, int(item["parameters"]))
                runs += 1
    return {
        "runs": runs,
        "verified_tokens": total_tokens,
        "largest_verified_parameter_count": maximum_parameters,
        "token_target_reached": total_tokens >= TARGET_TOKENS,
        "parameter_target_reached": maximum_parameters >= TARGET_PARAMETERS,
        "training_achieved": total_tokens >= TARGET_TOKENS and maximum_parameters >= TARGET_PARAMETERS,
    }

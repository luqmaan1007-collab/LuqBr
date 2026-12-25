import hashlib
import time

import pytest

from luqmind.training_targets import TrainingRecord, append_verified_record, verified_totals


def test_verified_ledger_requires_real_checkpoint(tmp_path):
    checkpoint = tmp_path / "weights.bin"
    checkpoint.write_bytes(b"trained-checkpoint")
    digest = hashlib.sha256(checkpoint.read_bytes()).hexdigest()
    dataset_digest = hashlib.sha256(b"dataset").hexdigest()
    now = int(time.time())
    record = TrainingRecord("run-1", str(checkpoint), digest, 1024, 2048, dataset_digest, now, now, True)
    ledger = tmp_path / "ledger.jsonl"
    append_verified_record(ledger, record)
    totals = verified_totals(ledger)
    assert totals["verified_tokens"] == 2048
    assert totals["training_achieved"] is False


def test_modified_checkpoint_invalidates_ledger(tmp_path):
    checkpoint = tmp_path / "weights.bin"
    checkpoint.write_bytes(b"trained-checkpoint")
    digest = hashlib.sha256(checkpoint.read_bytes()).hexdigest()
    dataset_digest = hashlib.sha256(b"dataset").hexdigest()
    now = int(time.time())
    ledger = tmp_path / "ledger.jsonl"
    append_verified_record(ledger, TrainingRecord("run-1", str(checkpoint), digest, 1024, 2048, dataset_digest, now, now, True))
    checkpoint.write_bytes(b"modified")
    with pytest.raises(ValueError):
        verified_totals(ledger)

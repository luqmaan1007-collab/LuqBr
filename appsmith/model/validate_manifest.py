#!/usr/bin/env python3
"""Strict provenance validator for AppSmith's reviewed source-code manifest."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path
from urllib.parse import urlparse

ALLOWED_LICENSES = {
    "Apache-2.0", "MIT", "BSD-2-Clause", "BSD-3-Clause",
    "ISC", "0BSD", "Unlicense",
}
EXTENSIONS = {
    ".html": "web", ".htm": "web", ".css": "web", ".js": "web",
    ".jsx": "web", ".ts": "web", ".tsx": "web",
    ".kt": "kotlin", ".kts": "kotlin",
    ".swift": "swift",
    ".lua": "luau",
}
SHA_RE = re.compile(r"^[0-9a-f]{40,64}$")
HEX256_RE = re.compile(r"^[0-9a-f]{64}$")
MAX_BYTES = 1_000_000


class ManifestError(ValueError):
    pass


def validate_row(row: dict, line_number: int) -> dict:
    required = {
        "repository", "commit", "path", "language", "spdx_license",
        "license_url", "source_url", "sha256",
    }
    missing = required - row.keys()
    if missing:
        raise ManifestError(f"line {line_number}: missing fields: {', '.join(sorted(missing))}")

    repo = row["repository"]
    if not isinstance(repo, str) or not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repo):
        raise ManifestError(f"line {line_number}: repository must be owner/name")
    if not isinstance(row["commit"], str) or not SHA_RE.fullmatch(row["commit"]):
        raise ManifestError(f"line {line_number}: commit must be an immutable 40–64 digit hex SHA")
    if row["spdx_license"] not in ALLOWED_LICENSES:
        raise ManifestError(f"line {line_number}: licence is not on the reviewed allowlist")
    if not isinstance(row["path"], str) or row["path"].startswith("/") or ".." in Path(row["path"]).parts:
        raise ManifestError(f"line {line_number}: unsafe repository path")

    extension = Path(row["path"]).suffix.lower()
    expected_language = EXTENSIONS.get(extension)
    if expected_language is None or row["language"] != expected_language:
        raise ManifestError(f"line {line_number}: unsupported extension/language combination")

    parsed = urlparse(row["source_url"])
    expected_prefix = f"/{repo}/{row['commit']}/"
    if parsed.scheme != "https" or parsed.netloc != "raw.githubusercontent.com" or not parsed.path.startswith(expected_prefix):
        raise ManifestError(f"line {line_number}: source_url must be raw.githubusercontent.com pinned to repository commit")
    if parsed.path[len(expected_prefix):] != row["path"]:
        raise ManifestError(f"line {line_number}: source_url path does not match manifest path")

    licence_url = urlparse(row["license_url"])
    if licence_url.scheme != "https" or licence_url.netloc != "github.com" or not licence_url.path.startswith(f"/{repo}/"):
        raise ManifestError(f"line {line_number}: license_url must point to the source repository on GitHub")

    if not isinstance(row["sha256"], str) or not HEX256_RE.fullmatch(row["sha256"]):
        raise ManifestError(f"line {line_number}: sha256 must be 64 lowercase hex characters")

    lowered = (repo + "/" + row["path"]).lower()
    if "terminal-bench" in lowered or "/terminal_bench/" in lowered or "/benchmark_tasks/" in lowered:
        raise ManifestError(f"line {line_number}: benchmark material is forbidden in training data")

    return row


def load_manifest(path: Path) -> list[dict]:
    accepted = []
    for line_number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        try:
            row = json.loads(raw)
        except json.JSONDecodeError as exc:
            raise ManifestError(f"line {line_number}: invalid JSON: {exc.msg}") from exc
        if not isinstance(row, dict):
            raise ManifestError(f"line {line_number}: each row must be a JSON object")
        accepted.append(validate_row(row, line_number))
    return accepted


def verify_bytes(row: dict, content: bytes) -> None:
    if len(content) > MAX_BYTES:
        raise ManifestError(f"source exceeds {MAX_BYTES} bytes")
    actual = hashlib.sha256(content).hexdigest()
    if actual != row["sha256"]:
        raise ManifestError(f"SHA-256 mismatch for {row['repository']}:{row['path']}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True, type=Path)
    args = parser.parse_args()
    rows = load_manifest(args.manifest)
    print(f"Manifest OK: {len(rows)} reviewed source records; benchmark-task exclusion enabled.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except ManifestError as exc:
        raise SystemExit(f"MANIFEST REJECTED: {exc}")

import json
import tempfile
import unittest
from pathlib import Path

from validate_manifest import ManifestError, load_manifest, validate_row


GOOD = {
    "repository": "example/project",
    "commit": "a" * 40,
    "path": "src/main.kt",
    "language": "kotlin",
    "spdx_license": "Apache-2.0",
    "license_url": "https://github.com/example/project/blob/" + "a" * 40 + "/LICENSE",
    "source_url": "https://raw.githubusercontent.com/example/project/" + "a" * 40 + "/src/main.kt",
    "sha256": "b" * 64,
}


class ManifestTests(unittest.TestCase):
    def test_accepts_pinned_permissive_source(self):
        self.assertEqual(validate_row(dict(GOOD), 1)["language"], "kotlin")

    def test_rejects_missing_licence(self):
        row = dict(GOOD, spdx_license="NOASSERTION")
        with self.assertRaises(ManifestError):
            validate_row(row, 1)

    def test_rejects_mutable_branch_url(self):
        row = dict(GOOD, source_url="https://raw.githubusercontent.com/example/project/main/src/main.kt")
        with self.assertRaises(ManifestError):
            validate_row(row, 1)

    def test_rejects_benchmark_contamination(self):
        row = dict(GOOD, repository="example/terminal-bench")
        row["source_url"] = "https://raw.githubusercontent.com/example/terminal-bench/" + "a" * 40 + "/src/main.kt"
        row["license_url"] = "https://github.com/example/terminal-bench/blob/" + "a" * 40 + "/LICENSE"
        with self.assertRaises(ManifestError):
            validate_row(row, 1)

    def test_empty_manifest_is_valid(self):
        with tempfile.TemporaryDirectory() as tmp:
            manifest = Path(tmp) / "manifest.jsonl"
            manifest.write_text("# Reviewed sources are added explicitly.\n", encoding="utf-8")
            self.assertEqual(load_manifest(manifest), [])

    def test_rejects_invalid_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            manifest = Path(tmp) / "manifest.jsonl"
            manifest.write_text("{bad json}\n", encoding="utf-8")
            with self.assertRaises(ManifestError):
                load_manifest(manifest)


if __name__ == "__main__":
    unittest.main()

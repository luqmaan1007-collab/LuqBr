import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


class MeshBootstrapTests(unittest.TestCase):
    def test_empty_dataset_is_populated_with_eight_valid_obj_files(self):
        script = Path(__file__).resolve().parents[1] / "training" / "generate_synthetic_meshes.py"
        with tempfile.TemporaryDirectory() as directory:
            result = subprocess.run(
                [sys.executable, str(script), "--output", directory, "--minimum", "8"],
                check=True,
                capture_output=True,
                text=True,
            )
            manifest = json.loads(result.stdout)
            self.assertEqual(manifest["valid_obj_count_after_generation"], 8)
            self.assertEqual(len(list(Path(directory).glob("synthetic_*.obj"))), 8)
            for path in Path(directory).glob("*.obj"):
                lines = path.read_text(encoding="utf-8").splitlines()
                self.assertGreaterEqual(sum(line.startswith("v ") for line in lines), 16)
                self.assertGreaterEqual(sum(line.startswith("f ") for line in lines), 8)


if __name__ == "__main__":
    unittest.main()

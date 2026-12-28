import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from luqmind.mcp import call_tool

VALID_OBJ = "v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n"

class MCPArtifactTests(unittest.TestCase):
    def test_invalid_code_is_rejected_before_workspace_write(self):
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {"LUQMIND_PROJECT_DIR": temp, "LUQMIND_QWEN_ENABLED": "0"}):
            with self.assertRaisesRegex(ValueError, "before it reached disk"):
                call_tool("project_write_file", {"path": "broken.py", "content": "def broken(:"}, "review-test")
            self.assertFalse(any(Path(temp).rglob("broken.py")))

    def test_html_text_artifact_has_preview_and_download(self):
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {"LUQMIND_ASSET_DIR": temp, "LUQMIND_QWEN_ENABLED": "0"}):
            result = call_tool("artifact_create_text_file", {"filename": "index.html", "content": "<!doctype html><html><body><h1>Hello</h1></body></html>"}, "review-test")["structuredContent"]
            self.assertIn("download", result)
            self.assertIn("<h1>Hello</h1>", result["preview_html"])
            self.assertTrue((Path(temp) / (result["id"] + ".html")).is_file())

    def test_local_onnx_mesh_output_is_reviewed_and_delivered_without_procedural_fallback(self):
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {"LUQMIND_ASSET_DIR": temp, "LUQMIND_QWEN_ENABLED": "0"}), patch("luqmind.mcp.generate_mesh_from_local_model", return_value={"model": "test-local-onnx", "provider": "local_onnx_3d", "obj": VALID_OBJ}), patch("luqmind.mcp.review_3d_with_qwen", return_value={"status": "passed", "passed": True}):
            result = call_tool("three_d_generate", {"prompt": "A test triangle mesh", "name": "triangle"}, "review-test")["structuredContent"]
            self.assertFalse(result["procedural_fallback"])
            self.assertTrue(result["reviewed"])
            self.assertTrue(any(item["format"] == "OBJ" for item in result["artifacts"]))
            self.assertTrue(any(item["format"] == "ZIP" for item in result["artifacts"]))

if __name__ == "__main__":
    unittest.main()

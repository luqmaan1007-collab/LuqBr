import base64
import os
import tempfile
import unittest

from luqmind.mcp import call_tool, list_tools

class McpArtifactToolTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.previous = os.environ.get("LUQMIND_PROJECT_DIR")
        self.previous_qwen = os.environ.get("LUQMIND_QWEN_ENABLED")
        self.previous_assets = os.environ.get("LUQMIND_ASSET_DIR")
        os.environ["LUQMIND_PROJECT_DIR"] = self.temp.name
        os.environ["LUQMIND_ASSET_DIR"] = str(__import__("pathlib").Path(self.temp.name) / "assets")
        os.environ["LUQMIND_QWEN_ENABLED"] = "0"

    def tearDown(self):
        if self.previous is None:
            os.environ.pop("LUQMIND_PROJECT_DIR", None)
        else:
            os.environ["LUQMIND_PROJECT_DIR"] = self.previous
        if self.previous_qwen is None:
            os.environ.pop("LUQMIND_QWEN_ENABLED", None)
        else:
            os.environ["LUQMIND_QWEN_ENABLED"] = self.previous_qwen
        if self.previous_assets is None:
            os.environ.pop("LUQMIND_ASSET_DIR", None)
        else:
            os.environ["LUQMIND_ASSET_DIR"] = self.previous_assets
        self.temp.cleanup()

    def test_agent_can_discover_dedicated_reviewers_and_document_creator(self):
        names = {tool["name"] for tool in list_tools()["tools"]}
        self.assertTrue({"code_review", "file_review", "3d_model_review", "project_create_document", "project_browser_test", "animation_generate"}.issubset(names))

    def test_code_reviewer_reports_corrupted_python(self):
        result = call_tool("code_review", {"filename": "broken.py", "content": "def broken(:"})
        self.assertFalse(result["structuredContent"]["passed"])
        self.assertIn("qwen_tool_review", result["structuredContent"])

    def test_file_reviewer_rejects_executable_artifact(self):
        encoded = base64.b64encode(b"MZ").decode()
        result = call_tool("file_review", {"filename": "app.exe", "content_base64": encoded})
        self.assertFalse(result["structuredContent"]["passed"])

    def test_mesh_reviewer_rejects_invalid_obj(self):
        result = call_tool("3d_model_review", {"filename": "broken.obj", "content": "v 0 0 0\nf 1 2 3\n"})
        self.assertFalse(result["structuredContent"]["passed"])

    def test_workspace_blocks_installer_outputs(self):
        with self.assertRaises(ValueError):
            call_tool("project_write_file", {"path": "release.apk", "content": "not allowed"})

    def test_workspace_rejects_corrupted_obj_before_write(self):
        with self.assertRaisesRegex(ValueError, "3D review"):
            call_tool("project_write_file", {"path": "broken.obj", "content": "v 0 0 0\\nf 1 2 3\\n"})

    def test_workspace_accepts_reviewed_obj(self):
        content = "v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n"
        result = call_tool("project_write_file", {"path": "triangle.obj", "content": content})
        self.assertTrue(result["structuredContent"]["review"]["passed"])
        self.assertTrue(result["structuredContent"]["download"].endswith("triangle.obj"))
        packaged = call_tool("project_package_zip", {"name": "mesh-project"})
        self.assertGreater(packaged["structuredContent"]["file_count"], 0)

    def test_removed_learned_mesh_tool_has_no_procedural_fallback(self):
        names = {tool["name"] for tool in list_tools()["tools"]}
        self.assertNotIn("learned_mesh_generate", names)
        with self.assertRaisesRegex(ValueError, "Unknown MCP tool"):
            call_tool("learned_mesh_generate", {"prompt": "a tree"})


    def test_sound_effect_is_saved_as_downloadable_wav(self):
        result = call_tool("sound_effect_generate", {"prompt": "soft bell chime", "duration": 0.3}, "sound-test")["structuredContent"]
        self.assertTrue(result["download"].endswith(".wav"))
        self.assertTrue(result["file_review"]["passed"])
        artifact_id = result["download"].split("/")[-2]
        self.assertTrue((__import__("pathlib").Path(os.environ["LUQMIND_ASSET_DIR"]) / (artifact_id + ".wav")).is_file())

    def test_browser_test_returns_a_screenshot_artifact(self):
        from unittest.mock import patch
        with patch("luqmind.mcp.run_browser_test", return_value={"executed": True, "status": "passed", "screenshot": {"download": "/v1/artifacts/test/screenshot.png"}}) as runner:
            result = call_tool("project_browser_test", {"path": "index.html"}, "browser-test")
        runner.assert_called_once()
        self.assertEqual(result["structuredContent"]["status"], "passed")
        self.assertIn("screenshot", result["structuredContent"])

if __name__ == "__main__":
    unittest.main()

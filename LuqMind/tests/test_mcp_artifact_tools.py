import base64
import os
import tempfile
import unittest

from luqmind.mcp import call_tool, list_tools

class McpArtifactToolTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.previous = os.environ.get("LUQMIND_PROJECT_DIR")
        os.environ["LUQMIND_PROJECT_DIR"] = self.temp.name

    def tearDown(self):
        if self.previous is None:
            os.environ.pop("LUQMIND_PROJECT_DIR", None)
        else:
            os.environ["LUQMIND_PROJECT_DIR"] = self.previous
        self.temp.cleanup()

    def test_agent_can_discover_dedicated_reviewers_and_document_creator(self):
        names = {tool["name"] for tool in list_tools()["tools"]}
        self.assertTrue({"code_review", "file_review", "3d_model_review", "project_create_document"}.issubset(names))

    def test_code_reviewer_reports_corrupted_python(self):
        result = call_tool("code_review", {"filename": "broken.py", "content": "def broken(:"})
        self.assertFalse(result["structuredContent"]["passed"])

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
        content = "v 0 0 0\\nv 1 0 0\\nv 0 1 0\\nf 1 2 3\\n"
        result = call_tool("project_write_file", {"path": "triangle.obj", "content": content})
        self.assertTrue(result["structuredContent"]["review"]["passed"])

    def test_missing_mesh_checkpoint_has_no_procedural_fallback(self):
        old = os.environ.get("LUQBOT_MESH_MODEL_PATH")
        os.environ["LUQBOT_MESH_MODEL_PATH"] = self.temp.name + "/missing"
        try:
            with self.assertRaisesRegex(RuntimeError, "Procedural geometry is disabled"):
                call_tool("learned_mesh_generate", {"prompt": "a tree"})
        finally:
            if old is None:
                os.environ.pop("LUQBOT_MESH_MODEL_PATH", None)
            else:
                os.environ["LUQBOT_MESH_MODEL_PATH"] = old

if __name__ == "__main__":
    unittest.main()

import base64
import tempfile
import unittest
import zipfile
from io import BytesIO
from pathlib import Path

from luqmind.uploads import save_upload


class UploadArchiveTests(unittest.TestCase):
    def test_zip_upload_lists_files_and_extracts_text_without_running_it(self):
        buffer = BytesIO()
        with zipfile.ZipFile(buffer, "w") as archive:
            archive.writestr("index.html", "<h1>Game</h1>")
            archive.writestr("src/main.py", "print('safe')")
        with tempfile.TemporaryDirectory() as temp:
            result = save_upload("project.zip", "application/zip", base64.b64encode(buffer.getvalue()).decode(), temp, "user-1")
        self.assertEqual(result["kind"], "archive")
        self.assertEqual(result["archive_file_count"], 2)
        self.assertIn("FILE: index.html", result["text"])
        self.assertIn("print('safe')", result["text"])

    def test_zip_upload_rejects_path_traversal(self):
        buffer = BytesIO()
        with zipfile.ZipFile(buffer, "w") as archive:
            archive.writestr("../outside.txt", "not safe")
        with tempfile.TemporaryDirectory() as temp:
            with self.assertRaisesRegex(ValueError, "unsafe path"):
                save_upload("project.zip", "application/zip", base64.b64encode(buffer.getvalue()).decode(), temp, "user-1")


if __name__ == "__main__":
    unittest.main()

import unittest

from luqmind.artifact_review import review_code, review_file, review_obj, BLOCKED_OUTPUT_EXTENSIONS

class ArtifactReviewTests(unittest.TestCase):
    def test_python_syntax_is_reviewed(self):
        self.assertTrue(review_code("main.py", "print('ok')")["passed"])
        self.assertFalse(review_code("main.py", "def broken(:")["passed"])

    def test_json_and_xml_are_reviewed(self):
        self.assertTrue(review_code("data.json", '{"ok": true}')["passed"])
        self.assertFalse(review_code("data.json", '{"ok": }')["passed"])
        self.assertFalse(review_code("scene.xml", "<scene>")["passed"])

    def test_obj_mesh_requires_valid_vertices_and_faces(self):
        valid = "v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n"
        invalid = "v 0 0 0\nf 1 2 3\n"
        self.assertTrue(review_obj(valid)["passed"])
        self.assertFalse(review_obj(invalid)["passed"])

    def test_pdf_signature_and_blocked_outputs(self):
        self.assertTrue(review_file("report.pdf", b"%PDF-1.7\n")["passed"])
        self.assertFalse(review_file("report.pdf", b"not a pdf")["passed"])
        self.assertFalse(review_file("app.exe", b"MZ")["passed"])
        self.assertIn(".ipa", BLOCKED_OUTPUT_EXTENSIONS)

    def test_code_reviewer_blocks_installers_and_model_checkpoints(self):
        self.assertFalse(review_code("app.apk", "not a package")["passed"])
        self.assertFalse(review_code("weights.gguf", "model data")["passed"])
        self.assertIn(".app", BLOCKED_OUTPUT_EXTENSIONS)

    def test_obj_negative_indices_are_checked_as_relative_indices(self):
        valid = "v 0 0 0\nv 1 0 0\nv 0 1 0\nf -3 -2 -1\n"
        invalid = "v 0 0 0\nv 1 0 0\nv 0 1 0\nf -4 -2 -1\n"
        self.assertTrue(review_obj(valid)["passed"])
        self.assertFalse(review_obj(invalid)["passed"])

if __name__ == "__main__":
    unittest.main()

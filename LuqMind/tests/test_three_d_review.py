import base64
import unittest
from unittest.mock import patch

from luqmind.three_d_review import review_3d_with_qwen


class ThreeDReviewTests(unittest.TestCase):
    @patch("luqmind.three_d_review.qwen_vision")
    @patch("luqmind.three_d_review._render_preview", return_value=b"png")
    def test_qwen_vision_checks_generated_mesh_against_prompt(self, render, vision):
        vision.return_value = {"model": "qwen2.5vl:3b", "text": '{"passed": true, "match_score": 94, "matches": ["triangular shape"], "missing": [], "quality_issues": [], "summary": "Matches the request."}'}
        result = review_3d_with_qwen("a simple triangle", "triangle.obj", obj_text="v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n")
        self.assertTrue(result["passed"])
        self.assertTrue(result["visual_inspection"])
        self.assertEqual(result["match_score"], 94)
        image = base64.b64decode(vision.call_args.args[0])
        self.assertEqual(image, b"png")

    @patch("luqmind.three_d_review.qwen_vision", return_value={"model": "qwen2.5vl:3b", "text": '{"passed": false, "match_score": 20, "matches": [], "missing": ["requested wings"], "quality_issues": [], "summary": "Does not match."}'})
    @patch("luqmind.three_d_review._render_preview", return_value=b"png")
    def test_qwen_rejects_semantic_mismatch(self, render, vision):
        result = review_3d_with_qwen("a bird with wings", "bird.obj", obj_text="v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n")
        self.assertFalse(result["passed"])
        self.assertEqual(result["status"], "failed")


if __name__ == "__main__":
    unittest.main()

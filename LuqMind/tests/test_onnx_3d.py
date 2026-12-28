import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from luqmind.onnx_3d import _model_path, _decode_tokens


class Local3DModelDiscoveryTests(unittest.TestCase):
    def test_discovers_3d_named_model_inside_model_library(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp) / "3d"
            folder.mkdir()
            (folder / "audio.onnx").write_bytes(b"audio")
            (folder / "3d.onnx").write_bytes(b"model")
            (folder / "extra.onnx").write_bytes(b"extra")
            with patch.dict("os.environ", {"LUQMIND_MODEL_LIBRARY": temp}):
                self.assertEqual(_model_path().name, "3d.onnx")

    def test_accepts_single_onnx_model_without_special_name(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp) / "3d"
            folder.mkdir()
            (folder / "mesh-transformer.onnx").write_bytes(b"model")
            with patch.dict("os.environ", {"LUQMIND_MODEL_LIBRARY": temp}):
                self.assertEqual(_model_path().name, "mesh-transformer.onnx")

    def test_decodes_byte_level_obj_tokens(self):
        self.assertEqual(_decode_tokens(list(b"v 0 0 0\\n")), "v 0 0 0\\n")


if __name__ == "__main__":
    unittest.main()

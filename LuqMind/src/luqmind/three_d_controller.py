import json
import secrets
from pathlib import Path

from .assets import asset_directory
from .learned_mesh import generate_mesh_from_local_model


def generate_ai_3d_asset(prompt, options=None):
    generated = generate_mesh_from_local_model(prompt)
    obj_text = generated.get("obj")
    if not isinstance(obj_text, str) or not obj_text.strip():
        raise RuntimeError("The local 3D ONNX model did not return OBJ geometry.")
    asset_id = secrets.token_hex(16)
    root = asset_directory()
    root.mkdir(parents=True, exist_ok=True)
    filename = (Path(str((options or {}).get("name") or "luqmind-model")).stem or "luqmind-model") + ".obj"
    (root / (asset_id + ".obj")).write_text(obj_text, encoding="utf-8")
    metadata = {"id": asset_id, "format": "obj", "filename": filename, "bytes": len(obj_text.encode("utf-8")), "prompt": prompt, "model": generated.get("model"), "generation": "local_onnx_3d"}
    (root / (asset_id + ".json")).write_text(json.dumps(metadata, ensure_ascii=False), encoding="utf-8")
    return {**metadata, "download": "/v1/artifacts/" + asset_id + "/" + filename}

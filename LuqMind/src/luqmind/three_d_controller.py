import base64
import json
import os
import secrets
import urllib.parse
import urllib.request

from .providers import generate_3d
from .assets import asset_directory

MAX_MODEL_BYTES = 80_000_000

def _decode_model(result):
    if not isinstance(result, dict):
        raise ValueError("3D provider response must be an object")
    encoded = result.get("glb_base64") or result.get("model_base64")
    if isinstance(encoded, str):
        try:
            data = base64.b64decode(encoded, validate=True)
        except Exception as exc:
            raise ValueError("3D provider returned invalid base64") from exc
    else:
        url = result.get("download_url")
        parsed = urllib.parse.urlparse(url or "")
        if parsed.scheme != "https" or not parsed.netloc:
            raise ValueError("3D provider must return glb_base64, model_base64, or an HTTPS download_url")
        request = urllib.request.Request(url, headers={"Accept": "model/gltf-binary, application/octet-stream"})
        with urllib.request.urlopen(request, timeout=300) as response:
            if response.geturl().split(":", 1)[0].lower() != "https":
                raise ValueError("3D provider download redirected away from HTTPS")
            data = response.read(MAX_MODEL_BYTES + 1)
    if not data or len(data) > MAX_MODEL_BYTES:
        raise ValueError("Generated 3D model must be between 1 byte and 80 MB")
    if not data.startswith(b"glTF"):
        raise ValueError("3D provider output is not a binary GLB file")
    return data

def generate_ai_3d_asset(prompt, options=None):
    if not isinstance(prompt, str) or not prompt.strip() or len(prompt) > 8000:
        raise ValueError("prompt must contain 1 to 8000 characters")
    settings = options if isinstance(options, dict) else {}
    allowed = {"quality", "style", "texture_resolution", "polygon_budget", "seed", "negative_prompt"}
    clean = {key: value for key, value in settings.items() if key in allowed}
    clean["output_format"] = "glb"
    response = generate_3d(prompt, clean)
    data = _decode_model(response)
    asset_id = secrets.token_hex(16)
    root = asset_directory()
    root.mkdir(parents=True, exist_ok=True)
    (root / (asset_id + ".glb")).write_bytes(data)
    metadata = {"id": asset_id, "format": "glb", "bytes": len(data), "prompt": prompt, "provider_model": os.getenv("LUQMIND_THREE_D_MODEL", ""), "generation": "pretrained_external_3d_model"}
    (root / (asset_id + ".json")).write_text(json.dumps(metadata, ensure_ascii=False), encoding="utf-8")
    return {**metadata, "download": "/v1/3d/assets/" + asset_id}

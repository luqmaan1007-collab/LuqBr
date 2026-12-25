import base64
import json
import os
import urllib.error
import urllib.request

class ProviderUnavailable(RuntimeError):
    pass

def _config(kind):
    prefix = "LUQMIND_" + kind.upper()
    endpoint = os.getenv(prefix + "_URL", "").strip()
    key = os.getenv(prefix + "_API_KEY", "").strip()
    model = os.getenv(prefix + "_MODEL", "").strip()
    if not endpoint or not key:
        raise ProviderUnavailable(kind + " provider is not configured. Set " + prefix + "_URL and " + prefix + "_API_KEY.")
    return endpoint, key, model

def _post(url, key, payload, timeout=180):
    request = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"}, method="POST")
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            raw = response.read(8_000_000)
            return json.loads(raw.decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read(2000).decode("utf-8", "replace")
        raise RuntimeError("Provider returned HTTP " + str(exc.code) + ": " + detail) from exc
    except (urllib.error.URLError, TimeoutError) as exc:
        raise RuntimeError("Provider connection failed: " + str(exc)) from exc

def provider_status():
    kinds = ("VISION", "IMAGE", "VIDEO", "AUDIO", "THREE_D")
    return {kind.lower(): {"configured": bool(os.getenv("LUQMIND_" + kind + "_URL", "").strip() and os.getenv("LUQMIND_" + kind + "_API_KEY", "").strip()), "model": os.getenv("LUQMIND_" + kind + "_MODEL", "")} for kind in kinds}

def analyze_image(image_b64, mime_type="image/png", prompt="Describe this image accurately."):
    endpoint, key, model = _config("vision")
    if not model:
        raise ProviderUnavailable("Set LUQMIND_VISION_MODEL.")
    if not isinstance(image_b64, str) or len(image_b64) > 12_000_000:
        raise ValueError("Image must be base64 text smaller than 9 MB.")
    payload = {"model": model, "messages": [{"role": "user", "content": [{"type": "text", "text": str(prompt)[:4000]}, {"type": "image_url", "image_url": {"url": "data:" + mime_type + ";base64," + image_b64}}]}], "max_tokens": 700}
    result = _post(endpoint.rstrip("/") + "/chat/completions", key, payload)
    return {"text": result.get("choices", [{}])[0].get("message", {}).get("content", ""), "provider_response_id": result.get("id"), "model": model}

def generate_image(prompt, size="1024x1024"):
    endpoint, key, model = _config("image")
    payload = {"prompt": str(prompt)[:8000], "size": size}
    if model:
        payload["model"] = model
    result = _post(endpoint.rstrip("/") + "/images/generations", key, payload, 300)
    return result

def generate_audio(text, voice="alloy", format="mp3"):
    endpoint, key, model = _config("audio")
    payload = {"input": str(text)[:12000], "voice": voice, "response_format": format}
    if model:
        payload["model"] = model
    request = urllib.request.Request(endpoint.rstrip("/") + "/audio/speech", data=json.dumps(payload).encode("utf-8"), headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"}, method="POST")
    try:
        with urllib.request.urlopen(request, timeout=300) as response:
            data = response.read(20_000_000)
            mime = response.headers.get("Content-Type", "audio/mpeg")
            return {"audio_base64": base64.b64encode(data).decode("ascii"), "mime_type": mime, "model": model}
    except urllib.error.HTTPError as exc:
        raise RuntimeError("Audio provider returned HTTP " + str(exc.code) + ": " + exc.read(2000).decode("utf-8", "replace")) from exc

def generate_video(prompt, options=None):
    endpoint, key, model = _config("video")
    payload = {"prompt": str(prompt)[:8000], "options": options if isinstance(options, dict) else {}}
    if model:
        payload["model"] = model
    return _post(endpoint, key, payload, 600)

def generate_3d(prompt, options=None):
    if os.getenv("LUQBOT_MESH_MODEL_PATH", "").strip() or os.path.isdir("artifacts/luqbot-mesh"):
        from .learned_mesh import generate_learned_mesh
        return generate_learned_mesh(prompt)
    endpoint, key, model = _config("three_d")
    payload = {"prompt": str(prompt)[:8000], "options": options if isinstance(options, dict) else {}}
    if model:
        payload["model"] = model
    return _post(endpoint, key, payload, 600)

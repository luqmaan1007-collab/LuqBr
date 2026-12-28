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
    if not isinstance(image_b64, str) or len(image_b64) > 34_000_000:
        raise ValueError("Image must be base64 text smaller than 25 MB.")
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
    endpoint, key, model = _config("three_d")
    if not isinstance(prompt, str) or not prompt.strip():
        raise ValueError("A non-empty 3D prompt is required.")
    payload = {
        "prompt": prompt[:8000],
        "options": options if isinstance(options, dict) else {},
        "output_format": "glb_or_obj",
        "return_file_data": True
    }
    if model:
        payload["model"] = model
    result = _post(endpoint, key, payload, 600)
    if not isinstance(result, dict):
        raise RuntimeError("The configured 3D provider must return a JSON object containing OBJ text or GLB base64.")
    return result

def chat_provider_configured():
    return bool(os.getenv("LUQMIND_CHAT_URL", "").strip() and os.getenv("LUQMIND_CHAT_API_KEY", "").strip() and os.getenv("LUQMIND_CHAT_MODEL", "").strip())

def stream_chat(messages, max_tokens=512):
    endpoint = os.getenv("LUQMIND_CHAT_URL", "").strip()
    key = os.getenv("LUQMIND_CHAT_API_KEY", "").strip()
    model = os.getenv("LUQMIND_CHAT_MODEL", "").strip()
    if not endpoint or not key or not model:
        raise ProviderUnavailable("Coherent chat inference is not configured. Set LUQMIND_CHAT_URL, LUQMIND_CHAT_API_KEY and LUQMIND_CHAT_MODEL to an OpenAI-compatible chat-completions provider. The experimental local checkpoint is disabled for normal chat.")
    payload = {"model": model, "messages": messages, "max_tokens": max(1, min(int(max_tokens), 2048)), "stream": True}
    request = urllib.request.Request(endpoint.rstrip("/") + "/chat/completions", data=json.dumps(payload).encode("utf-8"), headers={"Authorization": "Bearer " + key, "Content-Type": "application/json", "Accept": "text/event-stream"}, method="POST")
    try:
        with urllib.request.urlopen(request, timeout=180) as response:
            for raw_line in response:
                line = raw_line.decode("utf-8", "replace").strip()
                if not line.startswith("data:"):
                    continue
                data = line[5:].strip()
                if not data or data == "[DONE]":
                    continue
                try:
                    event = json.loads(data)
                except json.JSONDecodeError:
                    continue
                choices = event.get("choices") or []
                if not choices:
                    continue
                delta = choices[0].get("delta") or {}
                content = delta.get("content")
                if isinstance(content, str) and content:
                    yield content
    except urllib.error.HTTPError as exc:
        detail = exc.read(2000).decode("utf-8", "replace")
        raise RuntimeError("Chat provider returned HTTP " + str(exc.code) + ": " + detail) from exc
    except (urllib.error.URLError, TimeoutError) as exc:
        raise RuntimeError("Chat provider connection failed: " + str(exc)) from exc

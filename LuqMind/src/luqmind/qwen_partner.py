import json
import os
import urllib.error
import urllib.request


class QwenUnavailable(RuntimeError):
    pass


def qwen_config(vision=False):
    if os.getenv("LUQMIND_LOCAL_HELPER_ENABLED", os.getenv("LUQMIND_QWEN_ENABLED", "1")).strip().lower() in {"0", "false", "no", "off"}:
        raise QwenUnavailable("The local OpenAI helper is disabled.")
    endpoint = os.getenv("LUQMIND_OLLAMA_URL", os.getenv("LUQMIND_QWEN_URL", "http://127.0.0.1:11434")).strip().rstrip("/")
    model_name = "LUQMIND_QWEN_VISION_MODEL" if vision else "LUQMIND_LOCAL_MODEL"
    default_model = "qwen2.5vl:3b" if vision else "gpt-oss:20b"
    model = os.getenv(model_name, default_model).strip()
    if not endpoint or not model:
        raise QwenUnavailable("Set LUQMIND_QWEN_URL and the selected local model.")
    return endpoint, model


def qwen_status():
    try:
        endpoint, model = qwen_config()
        _, vision_model = qwen_config(vision=True)
        return {"enabled": True, "model": model, "vision_model": vision_model, "endpoint": endpoint, "role": "private_local_helper"}
    except QwenUnavailable:
        return {"enabled": False, "model": None, "vision_model": None, "role": "private_local_helper"}


def qwen_vision(image_base64, mime_type="image/png", prompt="Describe this image accurately."):
    endpoint, model = qwen_config(vision=True)
    if not isinstance(image_base64, str) or not image_base64 or len(image_base64) > 34_000_000:
        raise ValueError("Image must be base64 text smaller than 25 MB.")
    if not isinstance(mime_type, str) or not mime_type.startswith("image/"):
        raise ValueError("A valid image MIME type is required.")
    payload = {
        "model": model,
        "messages": [{
            "role": "user",
            "content": str(prompt)[:4000],
            "images": [image_base64]
        }],
        "stream": False,
        "options": {"temperature": 0.1, "num_predict": 700}
    }
    request = urllib.request.Request(
        endpoint + "/api/chat",
        data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST"
    )
    try:
        with urllib.request.urlopen(request) as response:
            result = json.loads(response.read(8_000_000).decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read(2000).decode("utf-8", "replace")
        raise QwenUnavailable("Local Qwen vision returned HTTP " + str(exc.code) + ": " + detail) from exc
    except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as exc:
        raise QwenUnavailable("Local Qwen vision is not reachable at " + endpoint + ": " + str(exc)) from exc
    content = (result.get("message") or {}).get("content", "")
    if not isinstance(content, str) or not content.strip():
        raise QwenUnavailable("Local Qwen vision returned an empty response.")
    return {"text": content.strip(), "model": model, "provider": "local_ollama"}


def qwen_chat(messages, max_tokens=512):
    endpoint, model = qwen_config()
    payload = {
        "model": model,
        "messages": [
            {"role": item["role"], "content": str(item.get("content", ""))[:5000]}
            for item in messages[-4:]
            if item.get("role") in {"system", "user", "assistant"}
        ],
        "stream": False,
        "think": False,
        "options": {
            "temperature": 0.2,
            "num_predict": max(32, min(int(max_tokens), 256))
        }
    }
    request = urllib.request.Request(
        endpoint + "/api/chat",
        data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST"
    )
    try:
        with urllib.request.urlopen(request, timeout=8) as response:
            result = json.loads(response.read(8_000_000).decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read(2000).decode("utf-8", "replace")
        raise QwenUnavailable("Local OpenAI model returned HTTP " + str(exc.code) + ": " + detail) from exc
    except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as exc:
        raise QwenUnavailable("Local OpenAI model is not reachable at " + endpoint + ": " + str(exc)) from exc
    content = (result.get("message") or {}).get("content", "")
    if not isinstance(content, str) or not content.strip():
        raise QwenUnavailable("Local OpenAI model returned an empty response.")
    return content.strip()

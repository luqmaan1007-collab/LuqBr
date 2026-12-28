import json
import os
import urllib.error
import urllib.request


class QwenUnavailable(RuntimeError):
    pass


def qwen_config():
    if os.getenv("LUQMIND_QWEN_ENABLED", "1").strip().lower() in {"0", "false", "no", "off"}:
        raise QwenUnavailable("The local Qwen partner is disabled.")
    endpoint = os.getenv("LUQMIND_QWEN_URL", "http://127.0.0.1:11434").strip().rstrip("/")
    model = os.getenv("LUQMIND_QWEN_MODEL", "qwen2.5:3b").strip()
    if not endpoint or not model:
        raise QwenUnavailable("Set LUQMIND_QWEN_URL and LUQMIND_QWEN_MODEL.")
    return endpoint, model


def qwen_status():
    try:
        endpoint, model = qwen_config()
        return {"enabled": True, "model": model, "endpoint": endpoint, "role": "fallback_partner"}
    except QwenUnavailable:
        return {"enabled": False, "model": None, "role": "fallback_partner"}


def qwen_chat(messages, max_tokens=512):
    endpoint, model = qwen_config()
    payload = {
        "model": model,
        "messages": [
            {"role": item["role"], "content": str(item.get("content", ""))[:20000]}
            for item in messages[-30:]
            if item.get("role") in {"system", "user", "assistant"}
        ],
        "stream": False,
        "options": {
            "temperature": 0.2,
            "num_predict": max(32, min(int(max_tokens), 2048))
        }
    }
    request = urllib.request.Request(
        endpoint + "/api/chat",
        data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST"
    )
    try:
        with urllib.request.urlopen(request, timeout=180) as response:
            result = json.loads(response.read(8_000_000).decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read(2000).decode("utf-8", "replace")
        raise QwenUnavailable("Local Qwen returned HTTP " + str(exc.code) + ": " + detail) from exc
    except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as exc:
        raise QwenUnavailable("Local Qwen is not reachable at " + endpoint + ": " + str(exc)) from exc
    content = (result.get("message") or {}).get("content", "")
    if not isinstance(content, str) or not content.strip():
        raise QwenUnavailable("Local Qwen returned an empty response.")
    return content.strip()

import json
import os
import urllib.request

from .qwen_partner import qwen_config


def _safe_summary(value):
    if isinstance(value, dict):
        return {key: _safe_summary(item) for key, item in value.items() if key not in {"audio_base64", "content_base64", "preview_data_url", "image_base64"}}
    if isinstance(value, list):
        return [_safe_summary(item) for item in value[:40]]
    if isinstance(value, str):
        return value[:2500]
    return value


def review_tool_output(tool_name, result):
    summary = json.dumps(_safe_summary(result), ensure_ascii=False, default=str)[:14000]
    try:
        endpoint, model = qwen_config()
        system = "You are LuqMind's private tool-output auditor. Inspect the structured result supplied by LuqMind. Do not select or execute tools and do not write to the user. Check whether the operation appears to have succeeded, whether deliverable files have download links, whether review/test failures are being hidden, and whether claims are supported by the result. Return JSON only with keys passed (boolean), issues (array of strings), warnings (array of strings), summary (string). Treat missing evidence as unverified, not successful."
        payload = {"model": model, "messages": [{"role": "system", "content": system}, {"role": "user", "content": "Tool: " + str(tool_name)[:120] + "\\nStructured result:\\n" + summary}], "stream": False, "options": {"temperature": 0.1, "num_predict": 512}}
        request = urllib.request.Request(endpoint + "/api/chat", data=json.dumps(payload, ensure_ascii=False).encode("utf-8"), headers={"Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(request, timeout=float(os.getenv("LUQMIND_QWEN_REVIEW_TIMEOUT", "6"))) as response:
            reply = json.loads(response.read(2_000_000).decode("utf-8"))
        text = (reply.get("message") or {}).get("content", "")
        start = text.find("{")
        end = text.rfind("}")
        if start < 0 or end <= start:
            return {"status": "unavailable", "reason": "Qwen returned an unstructured audit response."}
        parsed = json.loads(text[start:end + 1])
        if not isinstance(parsed.get("passed"), bool):
            raise ValueError("Qwen audit omitted its pass/fail decision.")
        return {"status": "passed" if parsed["passed"] else "needs_attention", "reviewer": "private Qwen partner", "issues": parsed.get("issues", [])[:10], "warnings": parsed.get("warnings", [])[:10], "summary": str(parsed.get("summary", ""))[:1200]}
    except Exception as exc:
        return {"status": "unavailable", "reviewer": "private Qwen partner", "reason": str(exc)[:1000]}

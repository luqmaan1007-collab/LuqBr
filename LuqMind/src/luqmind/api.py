import json
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

class APIError(RuntimeError):
    pass

class OpenAICompatibleClient:
    def __init__(self, config):
        self.config = config

    def chat(self, messages):
        if not self.config.api_ready:
            raise APIError(
                "Model API is not configured. Set LUQMIND_API_BASE_URL, LUQMIND_API_KEY, and LUQMIND_MODEL."
            )
        url = self.config.api_base_url + "/chat/completions"
        payload = json.dumps({
            "model": self.config.model,
            "messages": messages,
            "stream": False
        }).encode("utf-8")
        request = Request(
            url,
            data=payload,
            method="POST",
            headers={
                "Authorization": "Bearer " + self.config.api_key,
                "Content-Type": "application/json",
                "Accept": "application/json",
                "User-Agent": "LuqMind/1.0"
            }
        )
        try:
            with urlopen(request, timeout=self.config.timeout_seconds) as response:
                raw = response.read(8_000_001)
                if len(raw) > 8_000_000:
                    raise APIError("Provider response exceeded the 8 MB safety limit.")
            result = json.loads(raw.decode("utf-8"))
        except HTTPError as exc:
            detail = exc.read(2048).decode("utf-8", errors="replace")
            raise APIError(f"Provider returned HTTP {exc.code}: {detail}") from None
        except URLError as exc:
            raise APIError(f"Could not reach inference provider: {exc.reason}") from None
        except TimeoutError:
            raise APIError("Inference request timed out.") from None
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise APIError("Provider returned invalid JSON.") from None
        try:
            content = result["choices"][0]["message"]["content"]
        except (KeyError, IndexError, TypeError):
            raise APIError("Provider response did not contain choices[0].message.content.") from None
        if not isinstance(content, str):
            raise APIError("Provider returned a non-text message; this runtime currently supports text chat.")
        return content

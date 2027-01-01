from __future__ import annotations

import json
import os
from collections.abc import AsyncIterator, Sequence

import httpx


SYSTEM_PROMPT = """You are ZERO, a helpful general-purpose language model assistant.
Answer questions across a broad range of subjects, explain concepts, write and debug code,
reason carefully, brainstorm, summarize, and help with practical tasks.
Be honest about uncertainty. Do not invent sources, facts, tool use, or capabilities.
Use clear, direct language. Follow the user's requested language and format.
Do not reveal private hidden reasoning; provide concise explanations and conclusions."""


def build_messages(message: str, history: Sequence[dict[str, str]] | None = None) -> list[dict[str, str]]:
    messages = [{"role": "system", "content": SYSTEM_PROMPT}]
    if history:
        for item in history[-20:]:
            role = item.get("role")
            content = item.get("content", "")
            if role in {"user", "assistant"} and content.strip():
                messages.append({"role": role, "content": content[:12000]})
    if not history or messages[-1] != {"role": "user", "content": message}:
        messages.append({"role": "user", "content": message})
    return messages


class LocalLanguageModel:
    def __init__(self) -> None:
        self.base_url = os.getenv("ZERO_OLLAMA_URL", "http://127.0.0.1:11434").rstrip("/")
        self.model = os.getenv("ZERO_MODEL", "qwen3:4b")
        self.timeout = httpx.Timeout(connect=5.0, read=None, write=30.0, pool=5.0)

    async def generate(self, message: str, history: Sequence[dict[str, str]] | None = None) -> str:
        payload = {"model": self.model, "messages": build_messages(message, history), "stream": False, "think": False}
        async with httpx.AsyncClient(timeout=self.timeout) as client:
            response = await client.post(f"{self.base_url}/api/chat", json=payload)
            response.raise_for_status()
            data = response.json()
        return data.get("message", {}).get("content", "").strip()

    async def stream(self, message: str, history: Sequence[dict[str, str]] | None = None) -> AsyncIterator[str]:
        payload = {"model": self.model, "messages": build_messages(message, history), "stream": True, "think": False}
        async with httpx.AsyncClient(timeout=self.timeout) as client:
            async with client.stream("POST", f"{self.base_url}/api/chat", json=payload) as response:
                response.raise_for_status()
                async for line in response.aiter_lines():
                    if not line:
                        continue
                    data = json.loads(line)
                    piece = data.get("message", {}).get("content", "")
                    if piece:
                        yield piece
                    if data.get("done"):
                        break

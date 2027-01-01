from __future__ import annotations

import json
import os
import uuid
from pathlib import Path
from typing import AsyncIterator

from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse, StreamingResponse
from pydantic import BaseModel, Field
import httpx
import uvicorn

from .knowledge import Fact, KnowledgeStore
from .model import LocalLanguageModel


BASE_DIR = Path(__file__).resolve().parent
store = KnowledgeStore()
model = LocalLanguageModel()
app = FastAPI(title="ZERO General Language Model Server", version="0.2.0")


class ChatMessage(BaseModel):
    role: str = Field(pattern="^(user|assistant)$")
    content: str = Field(min_length=1, max_length=12000)


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)
    history: list[ChatMessage] = Field(default_factory=list, max_length=20)


class FactRequest(BaseModel):
    subject: str = Field(min_length=1, max_length=120)
    predicate: str = Field(min_length=1, max_length=40)
    object: str = Field(min_length=1, max_length=120)
    polarity: bool = True
    source: str = "api"
    confidence: float = Field(default=1.0, ge=0.0, le=1.0)


def history_payload(request: ChatRequest) -> list[dict[str, str]]:
    return [item.model_dump() for item in request.history]


@app.get("/")
async def home() -> FileResponse:
    return FileResponse(BASE_DIR / "static" / "index.html")


@app.get("/health")
async def health() -> dict[str, object]:
    return {
        "status": "ok",
        "name": "ZERO General Language Model Server",
        "version": "0.2.0",
        "facts": store.count(),
        "model": model.model,
        "provider": "ollama-local",
        "model_required": True,
    }


@app.post("/v1/knowledge")
async def add_knowledge(request: FactRequest) -> dict[str, object]:
    store.add(Fact(request.subject, request.predicate, request.object, request.polarity, request.source, request.confidence))
    return {"stored": True, "facts": store.count()}


@app.post("/v1/chat")
async def chat(request: ChatRequest) -> dict[str, object]:
    try:
        answer = await model.generate(request.message, history_payload(request))
    except (httpx.HTTPError, ValueError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=503, detail=f"Local model unavailable. Start Ollama and download {model.model}.") from exc
    return {"id": str(uuid.uuid4()), "response": answer, "kind": "language-model", "model": model.model, "evidence": []}


@app.post("/v1/chat/stream")
async def chat_stream(request: ChatRequest) -> StreamingResponse:
    response_id = str(uuid.uuid4())

    async def events() -> AsyncIterator[str]:
        meta = {"id": response_id, "kind": "language-model", "model": model.model, "evidence": []}
        yield f"event: meta\ndata: {json.dumps(meta, ensure_ascii=False)}\n\n"
        try:
            async for piece in model.stream(request.message, history_payload(request)):
                yield f"event: token\ndata: {json.dumps({'text': piece}, ensure_ascii=False)}\n\n"
            yield f"event: done\ndata: {json.dumps({'id': response_id})}\n\n"
        except (httpx.HTTPError, ValueError, json.JSONDecodeError):
            payload = json.dumps({"message": f"Local model unavailable. Start Ollama and download {model.model}."})
            yield f"event: error\ndata: {payload}\n\n"

    return StreamingResponse(events(), media_type="text/event-stream", headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no", "Connection": "keep-alive"})


def main() -> None:
    uvicorn.run("zero.server:app", host=os.getenv("ZERO_HOST", "127.0.0.1"), port=int(os.getenv("ZERO_PORT", "8765")), reload=False)


if __name__ == "__main__":
    main()

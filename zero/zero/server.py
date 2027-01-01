from __future__ import annotations

import asyncio
import json
import os
import uuid
from pathlib import Path
from typing import AsyncIterator

from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse, StreamingResponse
from pydantic import BaseModel, Field
import uvicorn

from .engine import RelationalInferenceEngine
from .knowledge import Fact, KnowledgeStore


BASE_DIR = Path(__file__).resolve().parent
store = KnowledgeStore()
engine = RelationalInferenceEngine(store)
app = FastAPI(title="ZERO Inference Server", version="0.1.0")


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)


class FactRequest(BaseModel):
    subject: str = Field(min_length=1, max_length=120)
    predicate: str = Field(min_length=1, max_length=40)
    object: str = Field(min_length=1, max_length=120)
    polarity: bool = True
    source: str = "api"
    confidence: float = Field(default=1.0, ge=0.0, le=1.0)


@app.get("/")
async def home() -> FileResponse:
    return FileResponse(BASE_DIR / "static" / "index.html")


@app.get("/health")
async def health() -> dict[str, object]:
    return {
        "status": "ok",
        "name": "ZERO Inference Server",
        "version": "0.1.0",
        "facts": store.count(),
        "model_required": False,
        "reasoning": "relational-symbolic",
    }


@app.post("/v1/knowledge")
async def add_knowledge(request: FactRequest) -> dict[str, object]:
    store.add(
        Fact(
            request.subject,
            request.predicate,
            request.object,
            request.polarity,
            request.source,
            request.confidence,
        )
    )
    return {"stored": True, "facts": store.count()}


@app.post("/v1/chat")
async def chat(request: ChatRequest) -> dict[str, object]:
    result = engine.respond(request.message)
    return {
        "id": str(uuid.uuid4()),
        "response": result.text,
        "kind": result.kind,
        "evidence": list(result.evidence),
    }


@app.post("/v1/chat/stream")
async def chat_stream(request: ChatRequest) -> StreamingResponse:
    result = engine.respond(request.message)
    response_id = str(uuid.uuid4())

    async def events() -> AsyncIterator[str]:
        meta = {"id": response_id, "kind": result.kind, "evidence": list(result.evidence)}
        yield f"event: meta\\ndata: {json.dumps(meta, ensure_ascii=False)}\\n\\n"
        words = result.text.split(" ")
        for index, word in enumerate(words):
            piece = word if index == 0 else " " + word
            payload = json.dumps({"text": piece}, ensure_ascii=False)
            yield f"event: token\\ndata: {payload}\\n\\n"
            await asyncio.sleep(0.012)
        yield f"event: done\\ndata: {json.dumps({'id': response_id})}\\n\\n"

    return StreamingResponse(
        events(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "X-Accel-Buffering": "no",
            "Connection": "keep-alive",
        },
    )


def main() -> None:
    uvicorn.run(
        "zero.server:app",
        host=os.getenv("ZERO_HOST", "127.0.0.1"),
        port=int(os.getenv("ZERO_PORT", "8765")),
        reload=False,
    )


if __name__ == "__main__":
    main()

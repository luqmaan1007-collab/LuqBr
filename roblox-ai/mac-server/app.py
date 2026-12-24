import json
import os
import threading
import time
import uuid
from threading import Thread

import requests
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from pathlib import Path

OLLAMA_URL = os.getenv("OLLAMA_URL", "http://127.0.0.1:11434").rstrip("/")
DEFAULT_MODEL = os.getenv("OLLAMA_MODEL", "qwen2.5-coder:0.5b")
SYSTEM = (
    "You are LuqBr Roblox AI. Always answer in English. Help with Roblox Studio, "
    "Luau, game design and procedural polygon meshes. Write secure server-authoritative "
    "Luau. Never claim code was run or a game published."
)
app = FastAPI(title="LuqBr Mac AI Server", version="1.0")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

sessions = {}
generation_lock = threading.Lock()
MAX_SESSIONS = 32


def ollama_chat(messages, model, stream=False, num_predict=700, json_mode=False):
    payload = {
        "model": model or DEFAULT_MODEL,
        "messages": messages,
        "stream": stream,
        "options": {"temperature": 0.25, "top_p": 0.9, "num_predict": num_predict, "num_ctx": 4096},
    }
    if json_mode:
        payload["format"] = "json"
    return requests.post(OLLAMA_URL + "/api/chat", json=payload, stream=stream, timeout=(10, 300))


def json_output(system, prompt, model, tokens):
    with generation_lock:
        response = ollama_chat(
            [{"role": "system", "content": system}, {"role": "user", "content": prompt}],
            model, stream=False, num_predict=tokens, json_mode=True
        )
        response.raise_for_status()
        raw = response.json().get("message", {}).get("content", "")
    return json.loads(raw)


def validate_mesh(data):
    vertices, triangles = data.get("vertices"), data.get("triangles")
    if not isinstance(vertices, list) or not isinstance(triangles, list):
        raise ValueError("Mesh must contain vertices and triangles")
    if not 3 <= len(vertices) <= 12000 or not 1 <= len(triangles) <= 20000:
        raise ValueError("Mesh exceeds geometry limits")
    clean_vertices = []
    for vertex in vertices:
        if not isinstance(vertex, list) or len(vertex) != 3:
            raise ValueError("Invalid vertex")
        if not all(isinstance(n, (int, float)) for n in vertex):
            raise ValueError("Vertex coordinates must be numbers")
        clean_vertices.append([max(-100.0, min(100.0, float(n))) for n in vertex])
    for tri in triangles:
        if not isinstance(tri, list) or len(tri) != 3 or not all(isinstance(n, int) for n in tri):
            raise ValueError("Invalid triangle")
        if min(tri) < 1 or max(tri) > len(clean_vertices) or len(set(tri)) != 3:
            raise ValueError("Triangle index out of range")
    return {
        "name": str(data.get("name", "LuqBr Polygon Mesh"))[:60],
        "description": str(data.get("description", ""))[:300],
        "color": str(data.get("color", "Medium stone grey"))[:40],
        "vertices": clean_vertices,
        "triangles": triangles,
    }


@app.get("/")
def home():
    page = Path(__file__).with_name("index.html")
    if page.exists():
        return FileResponse(page)
    return {"service": "LuqBr Mac AI Server", "status": "online", "docs": "/docs"}


@app.get("/health")
def health():
    try:
        response = requests.get(OLLAMA_URL + "/api/tags", timeout=3)
        response.raise_for_status()
        available = [item.get("name", "") for item in response.json().get("models", [])]
        return {
            "ok": True,
            "service": "LuqBr Mac AI Server",
            "provider": "Ollama running on your Mac",
            "defaultModel": DEFAULT_MODEL,
            "models": available,
            "authenticationRequired": False,
        }
    except Exception as exc:
        return JSONResponse({"ok": False, "error": "Ollama is not reachable: " + str(exc)[:180]}, status_code=503)


@app.get("/v1/models")
def models():
    try:
        response = requests.get(OLLAMA_URL + "/api/tags", timeout=5)
        response.raise_for_status()
        items = [{"id": item.get("name", ""), "object": "model"} for item in response.json().get("models", [])]
        return {"data": items, "default": DEFAULT_MODEL}
    except Exception as exc:
        return JSONResponse({"error": str(exc)[:250]}, status_code=503)


@app.post("/v1/chat")
def chat(body: dict):
    prompt = str(body.get("prompt", "")).strip()[:6000]
    if not prompt:
        return JSONResponse({"error": "prompt required"}, status_code=400)
    model = str(body.get("model") or DEFAULT_MODEL)[:120]
    history = body.get("history", [])[-8:] if isinstance(body.get("history"), list) else []
    messages = [{"role": "system", "content": SYSTEM}]
    for item in history:
        if isinstance(item, dict) and item.get("role") in ("user", "assistant"):
            messages.append({"role": item["role"], "content": str(item.get("content", ""))[:2500]})
    messages.append({"role": "user", "content": prompt})

    sid = str(uuid.uuid4())
    sessions[sid] = {"chunks": [], "done": False, "error": None, "created": time.time()}
    while len(sessions) > MAX_SESSIONS:
        oldest = min(sessions, key=lambda key: sessions[key]["created"])
        sessions.pop(oldest, None)

    def work():
        try:
            with generation_lock:
                response = ollama_chat(messages, model, stream=True, num_predict=700)
                response.raise_for_status()
                for line in response.iter_lines():
                    if not line:
                        continue
                    item = json.loads(line.decode("utf-8"))
                    piece = item.get("message", {}).get("content", "")
                    if piece:
                        sessions[sid]["chunks"].append(piece)
                    if item.get("done"):
                        break
        except Exception as exc:
            sessions[sid]["error"] = str(exc)[:300]
        finally:
            sessions[sid]["done"] = True

    Thread(target=work, daemon=True).start()
    return {"sessionId": sid}


@app.get("/v1/chat/{sid}/stream")
def poll(sid: str, after: int = 0):
    state = sessions.get(sid)
    if state is None:
        return JSONResponse({"error": "Unknown session"}, status_code=404)
    return {
        "chunks": state["chunks"][max(0, after):],
        "next": len(state["chunks"]),
        "done": state["done"],
        "error": state["error"],
    }


@app.post("/v1/model")
def make_mesh(body: dict):
    prompt = str(body.get("prompt", "")).strip()[:1500]
    if not prompt:
        return JSONResponse({"error": "prompt required"}, status_code=400)
    model = str(body.get("model") or DEFAULT_MODEL)[:120]
    try:
        data = json_output(
            "Create a low-poly Roblox EditableMesh. Return JSON only with name, description, color, "
            "vertices and triangles. vertices are XYZ arrays; triangles are 1-based index triples. "
            "Use at most 300 vertices and 500 triangles. Coordinates -100 to 100. No markdown.",
            prompt, model, 1800
        )
        return {"mesh": validate_mesh(data)}
    except Exception as exc:
        return JSONResponse({"error": str(exc)[:300]}, status_code=502)


@app.post("/v1/game")
def make_game(body: dict):
    prompt = str(body.get("prompt", "")).strip()[:3000]
    if not prompt:
        return JSONResponse({"error": "prompt required"}, status_code=400)
    model = str(body.get("model") or DEFAULT_MODEL)[:120]
    try:
        data = json_output(
            "Create a playable Roblox starter game. Return JSON only with title, summary and files. "
            "files contains 2-6 objects with name, container, kind and source. container must be "
            "ServerScriptService, StarterPlayerScripts or ReplicatedStorage. kind is script, local or module. "
            "Use Luau. Include a gameplay loop and client UI. Validate RemoteEvents. No external URLs, "
            "asset requires, backdoors, obfuscation or data exfiltration. Each source maximum 5000 chars.",
            prompt, model, 2600
        )
        allowed = ("ServerScriptService", "StarterPlayerScripts", "ReplicatedStorage")
        files = []
        for i, item in enumerate(data.get("files", [])[:6]):
            if not isinstance(item, dict):
                continue
            source = str(item.get("source", ""))[:5000]
            if source:
                files.append({
                    "name": str(item.get("name", "Generated" + str(i + 1)))[:50],
                    "container": item.get("container") if item.get("container") in allowed else "ServerScriptService",
                    "kind": item.get("kind") if item.get("kind") in ("script", "local", "module") else "script",
                    "source": source,
                })
        if not files:
            raise ValueError("No usable Luau files returned")
        return {
            "title": str(data.get("title", "LuqBr Game"))[:80],
            "summary": str(data.get("summary", ""))[:300],
            "files": files,
        }
    except Exception as exc:
        return JSONResponse({"error": str(exc)[:300]}, status_code=502)

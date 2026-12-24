import json, os, threading, time, uuid
from collections import defaultdict, deque
from threading import Thread
import torch
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from transformers import AutoModelForCausalLM, AutoTokenizer, TextIteratorStreamer

MODEL_ID = os.getenv("MODEL_ID", "Qwen/Qwen2.5-Coder-0.5B-Instruct")
SYSTEM = "You are LuqBr Roblox AI. Always answer in English. Help with Roblox Studio, Luau, game design and procedural polygon meshes. Write secure server-authoritative Luau. Never claim code was run or a game published."
app = FastAPI(title="LuqBr Roblox AI", version="1.0")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])
tokenizer = None
model = None
lock = threading.Lock()
sessions = {}
limits = defaultdict(deque)

@app.on_event("startup")
def startup():
    global tokenizer, model
    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID)
    model = AutoModelForCausalLM.from_pretrained(MODEL_ID, torch_dtype=torch.float32, low_cpu_mem_usage=True)
    model.eval()

@app.middleware("http")
async def rate_limit(request: Request, call_next):
    if request.method == "POST" and request.url.path in ("/v1/chat", "/v1/model", "/v1/game"):
        ip = request.client.host if request.client else "unknown"
        now = time.time()
        q = limits[ip]
        while q and now - q[0] > 60:
            q.popleft()
        if len(q) >= 8:
            return JSONResponse({"error": "Rate limit reached; wait one minute."}, status_code=429)
        q.append(now)
    return await call_next(request)

def generate(messages, limit=700):
    prompt = tokenizer.apply_chat_template(messages, tokenize=False, add_generation_prompt=True)
    inputs = tokenizer(prompt, return_tensors="pt")
    with lock, torch.inference_mode():
        output = model.generate(**inputs, max_new_tokens=limit, do_sample=True, temperature=0.25,
                                top_p=0.9, pad_token_id=tokenizer.eos_token_id)
    return tokenizer.decode(output[0][inputs["input_ids"].shape[1]:], skip_special_tokens=True)

def json_output(system, prompt, tokens):
    raw = generate([{"role": "system", "content": system}, {"role": "user", "content": prompt}], tokens)
    start, end = raw.find("{"), raw.rfind("}")
    if start < 0 or end <= start:
        raise ValueError("Model did not return JSON")
    return json.loads(raw[start:end + 1])

def validate_mesh(data):
    vs, ts = data.get("vertices"), data.get("triangles")
    if not isinstance(vs, list) or not isinstance(ts, list) or not 3 <= len(vs) <= 12000 or not 1 <= len(ts) <= 20000:
        raise ValueError("Mesh exceeds geometry limits")
    vertices = []
    for v in vs:
        if not isinstance(v, list) or len(v) != 3 or not all(isinstance(n, (int, float)) for n in v):
            raise ValueError("Invalid vertex")
        vertices.append([max(-100.0, min(100.0, float(n))) for n in v])
    for tri in ts:
        if not isinstance(tri, list) or len(tri) != 3 or not all(isinstance(n, int) for n in tri):
            raise ValueError("Invalid triangle")
        if min(tri) < 1 or max(tri) > len(vertices) or len(set(tri)) != 3:
            raise ValueError("Triangle index out of range")
    return {"name": str(data.get("name", "LuqBr Polygon Mesh"))[:60],
            "description": str(data.get("description", ""))[:300],
            "color": str(data.get("color", "Medium stone grey"))[:40],
            "vertices": vertices, "triangles": ts}

@app.get("/")
def home():
    return {"service": "LuqBr Roblox AI", "status": "online", "docs": "/docs"}

@app.get("/health")
def health():
    return {"ok": True, "service": "LuqBr Roblox AI", "provider": "Hugging Face Spaces",
            "defaultModel": MODEL_ID, "models": [MODEL_ID], "authenticationRequired": False}

@app.get("/v1/models")
def models():
    return {"data": [{"id": MODEL_ID, "object": "model"}], "default": MODEL_ID}

@app.post("/v1/chat")
def chat(body: dict):
    prompt = str(body.get("prompt", "")).strip()[:6000]
    if not prompt:
        return JSONResponse({"error": "prompt required"}, status_code=400)
    sid = str(uuid.uuid4())
    sessions[sid] = {"chunks": [], "done": False, "error": None}
    history = body.get("history", [])[-8:] if isinstance(body.get("history"), list) else []
    messages = [{"role": "system", "content": SYSTEM}]
    for item in history:
        if isinstance(item, dict) and item.get("role") in ("user", "assistant"):
            messages.append({"role": item["role"], "content": str(item.get("content", ""))[:2500]})
    messages.append({"role": "user", "content": prompt})
    def work():
        try:
            prompt_text = tokenizer.apply_chat_template(messages, tokenize=False, add_generation_prompt=True)
            inputs = tokenizer(prompt_text, return_tensors="pt")
            streamer = TextIteratorStreamer(tokenizer, skip_prompt=True, skip_special_tokens=True, timeout=180)
            def produce():
                try:
                    with lock, torch.inference_mode():
                        model.generate(**inputs, streamer=streamer, max_new_tokens=700,
                            do_sample=True, temperature=0.25, top_p=0.9,
                            pad_token_id=tokenizer.eos_token_id)
                except Exception as exc:
                    sessions[sid]["error"] = str(exc)[:300]
                    streamer.end()
            producer = Thread(target=produce, daemon=True)
            producer.start()
            for piece in streamer:
                if piece:
                    sessions[sid]["chunks"].append(piece)
            producer.join()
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
    return {"chunks": state["chunks"][max(0, after):], "next": len(state["chunks"]),
            "done": state["done"], "error": state["error"]}

@app.post("/v1/model")
def make_mesh(body: dict):
    prompt = str(body.get("prompt", "")).strip()[:1500]
    if not prompt:
        return JSONResponse({"error": "prompt required"}, status_code=400)
    try:
        data = json_output("Create a detailed low-poly Roblox EditableMesh. Return ONLY JSON with name, description, color, vertices and triangles. vertices are XYZ arrays; triangles are 1-based index triples. Maximum 12000 vertices and 20000 triangles. Coordinates -100 to 100. No markdown.", prompt, 1800)
        return {"mesh": validate_mesh(data)}
    except Exception as exc:
        return JSONResponse({"error": str(exc)[:300]}, status_code=502)

@app.post("/v1/game")
def make_game(body: dict):
    prompt = str(body.get("prompt", "")).strip()[:3000]
    if not prompt:
        return JSONResponse({"error": "prompt required"}, status_code=400)
    try:
        data = json_output("Create a playable Roblox starter game. Return ONLY JSON with title, summary and files. files contains 2-6 objects with name, container, kind and source. container must be ServerScriptService, StarterPlayerScripts or ReplicatedStorage. kind is script, local or module. Use Luau. Include gameplay loop and client UI. Validate RemoteEvents. No external URLs, asset requires, backdoors, obfuscation or data exfiltration. Each source maximum 9000 chars.", prompt, 2600)
        allowed = ("ServerScriptService", "StarterPlayerScripts", "ReplicatedStorage")
        files = []
        for i, item in enumerate(data.get("files", [])[:6]):
            if not isinstance(item, dict):
                continue
            source = str(item.get("source", ""))[:9000]
            if source:
                files.append({"name": str(item.get("name", "Generated" + str(i + 1)))[:50],
                    "container": item.get("container") if item.get("container") in allowed else "ServerScriptService",
                    "kind": item.get("kind") if item.get("kind") in ("script", "local", "module") else "script",
                    "source": source})
        if not files:
            raise ValueError("No usable Luau files returned")
        return {"title": str(data.get("title", "LuqBr Game"))[:80],
                "summary": str(data.get("summary", ""))[:300], "files": files}
    except Exception as exc:
        return JSONResponse({"error": str(exc)[:300]}, status_code=502)

import secrets
import threading
import time
from collections import deque

_lock = threading.RLock()
_jobs = {}
_results = {}

def enqueue(identity, command):
    if not isinstance(command, dict):
        raise ValueError("command must be an object")
    if command.get("type") not in {"create_parts", "clear_generated"}:
        raise ValueError("Unsupported Studio command")
    if command["type"] == "create_parts":
        parts = command.get("parts", [])
        if not isinstance(parts, list) or not 1 <= len(parts) <= 300:
            raise ValueError("parts must contain 1 to 300 objects")
        clean = []
        for index, part in enumerate(parts):
            if not isinstance(part, dict):
                raise ValueError("Each part must be an object")
            def vector(key, default, low, high):
                value = part.get(key, default)
                if not isinstance(value, (list, tuple)) or len(value) != 3:
                    raise ValueError(key + " must be a three-number array")
                result = [float(item) for item in value]
                if any(item != item or abs(item) > high for item in result):
                    raise ValueError(key + " contains an invalid value")
                return [max(low, min(high, item)) for item in result]
            shape = part.get("shape", "Block")
            if shape not in {"Block", "Ball", "Cylinder", "Wedge"}:
                shape = "Block"
            clean.append({"name": str(part.get("name", "LuqMindPart"))[:80], "shape": shape, "size": vector("size", [4,4,4], 0.2, 512), "position": vector("position", [0,5 + index * 5,0], -10000, 10000), "color": vector("color", [0.7,0.7,0.7], 0, 1), "material": str(part.get("material", "SmoothPlastic"))[:40]})
        command = {"type": "create_parts", "parts": clean}
    job = {"id": secrets.token_hex(12), "command": command, "created_at": time.time()}
    with _lock:
        queue = _jobs.setdefault(identity, deque())
        if len(queue) >= 20:
            raise ValueError("Studio queue is full")
        queue.append(job)
    return {"job_id": job["id"], "status": "queued", "part_count": len(command.get("parts", []))}

def next_job(identity):
    with _lock:
        queue = _jobs.setdefault(identity, deque())
        return {"job": queue.popleft() if queue else None}

def complete(identity, job_id, result):
    if not isinstance(job_id, str) or len(job_id) > 64 or not isinstance(result, dict):
        raise ValueError("job_id and result are required")
    with _lock:
        current = _results.setdefault(identity, {})
        current[job_id] = {"result": result, "completed_at": time.time()}
        while len(current) > 100:
            current.pop(next(iter(current)))
    return {"job_id": job_id, "accepted": True}

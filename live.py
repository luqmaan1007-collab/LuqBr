"""Live agent: write, check, fix, streamed to the browser."""
import json, os, re, secrets, shutil, subprocess, time
from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import FileResponse, StreamingResponse
import agent

TOKEN = os.getenv("APP_TOKEN") or secrets.token_urlsafe(16)
app = FastAPI()
def auth(t):
    if not secrets.compare_digest((t or "").encode(), TOKEN.encode()): raise HTTPException(401, "Wrong token")

def check(folder):
    errors = []
    if not (folder / "www/index.html").is_file(): return ["www/index.html is missing"]
    for f in folder.glob("www/**/*"):
        if f.suffix not in (".js", ".html") or not shutil.which("node"): continue
        text = f.read_text(errors="ignore")
        for code in ([text] if f.suffix == ".js" else re.findall(r"<script>(.*?)</script>", text, re.S)):
            p = subprocess.run(["node", "--check", "-"], input=code, capture_output=True, text=True, timeout=30)
            if p.returncode: errors.append(f"{f.name}: {p.stderr[-300:]}")
    return errors

@app.post("/agent")
def run(job: dict, x_token: str = Header(None)):
    auth(x_token)
    def events():
        task = job["prompt"]
        for attempt in range(1, 4):
            yield f"Writing code (attempt {attempt})\n"
            try: result = agent.build(task, job["target"])
            except Exception as e: yield f"Error: {e}\n"; return
            pid = result["id"]
            for f in result["files"]: yield f"Edited {f}\n"
            yield "Checking\n"
            errors = [] if job["target"] == "roblox" and result["files"] else check(agent.folder_of(pid))
            if not errors: yield "Checks passed\n" + f"ID {pid}\n"; return
            yield "Found: " + "; ".join(errors) + "\nFixing\n"
            task = job["prompt"] + "\nFix these errors: " + "; ".join(errors)
        yield "Could not fix it after 3 attempts\n"
    return StreamingResponse(events(), media_type="text/plain")

@app.post("/run/{pid}")
def command(pid: str, job: dict, x_token: str = Header(None)):
    auth(x_token)
    try: p = subprocess.run(job["cmd"], shell=True, cwd=agent.folder_of(pid), capture_output=True, text=True, timeout=120)
    except Exception as e: return {"output": str(e)}
    return {"output": (p.stdout + p.stderr)[-4000:] + f"\nexit {p.returncode}"}

@app.api_route("/cloud/{pid}", methods=["GET", "POST"])
def cloud(pid: str, x_token: str = Header(None), method: str = "status"):
    auth(x_token)
    try: return agent.cloud_build(pid) if method == "build" else agent.cloud_status(pid)
    except Exception as e: raise HTTPException(500, str(e))

@app.get("/preview/{pid}/{name:path}")
def preview(pid: str, name: str):
    www = agent.folder_of(pid) / "www"; path = (www / name).resolve()
    if not path.is_relative_to(www) or not path.is_file(): raise HTTPException(404)
    return FileResponse(path, headers={"Content-Security-Policy": "sandbox allow-scripts"})
@app.get("/")
def home(): return FileResponse(agent.Path(__file__).parent / "static/index.html")
print("\nAPP TOKEN:", TOKEN, "\n")

import base64, json, os, re, shutil, time, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).parent.resolve() / "workspace"
URL = os.getenv("MODEL_URL", "http://127.0.0.1:8080/v1").rstrip("/")
BASE = """You are AppSmith. You ONLY build web apps, Android apps, iOS apps and Roblox games; refuse anything else.
Reply only with complete files, each exactly as:
=== FILE: relative/path ===
content
=== END ===
"""
WEB = "Write a mobile-friendly app as www/index.html plus optional CSS and JS in www/. Relative paths, no build step, no CDN."
ROBLOX = "Write Luau only, in src/server/*.server.lua, src/client/*.client.lua, src/shared/*.lua. Create maps, parts and UI from code."

def http(url, data=None, headers={}, method=None):
    req = urllib.request.Request(url, json.dumps(data).encode() if data is not None else None,
          {"Content-Type": "application/json", **headers}, method=method)
    with urllib.request.urlopen(req, timeout=1800) as r:
        body = r.read()
    return json.loads(body) if body else {}

def folder_of(pid):
    if not re.fullmatch(r"(web|android|ios|roblox)-\d+", pid): raise ValueError("bad id")
    return ROOT / pid

def build(prompt: str, target: str):
    if target not in ("web", "android", "ios", "roblox"): raise ValueError("bad target")
    pid = f"{target}-{int(time.time())}"
    folder = folder_of(pid); folder.mkdir(parents=True)
    msgs = [{"role": "system", "content": BASE + (ROBLOX if target == "roblox" else WEB)},
            {"role": "user", "content": prompt}]
    files = []
    for attempt in range(2):
        reply = http(URL + "/chat/completions",
            {"messages": msgs, "temperature": 0.2, "max_tokens": 12000,
             "chat_template_kwargs": {"enable_thinking": False}},
            {"Authorization": "Bearer " + os.getenv("MODEL_KEY", "none")})["choices"][0]["message"]["content"]
        for name, body in re.findall(r"=== FILE: (.+?) ===\n(.*?)\n=== END ===", reply, re.S):
            path = (folder / name.strip()).resolve()
            allowed = folder / ("src" if target == "roblox" else "www")
            if not path.is_relative_to(allowed): continue
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(re.sub(r"^```\w*\n|\n```$", "", body) + "\n", encoding="utf-8")
            files.append(path.relative_to(folder).as_posix())
        if files and (target == "roblox" or "www/index.html" in files): break
        msgs += [{"role": "assistant", "content": reply},
                 {"role": "user", "content": "Required files are missing. Resend all files in the exact format."}]
    shutil.make_archive(str(folder), "zip", folder)
    return {"id": pid, "files": files}

def github(path, data=None, method=None):
    return http(f"https://api.github.com/repos/{os.environ['GITHUB_REPO']}/{path}", data,
        {"Authorization": "Bearer " + os.environ["GITHUB_TOKEN"], "Accept": "application/vnd.github+json"}, method)

def cloud_build(pid: str):
    folder = folder_of(pid)
    files = [f for f in folder.rglob("*") if f.is_file()]
    if not files: raise ValueError("nothing to build")
    for f in files:
        rel = urllib.parse.quote(f.relative_to(folder).as_posix())
        github(f"contents/builds/{pid}/{rel}", {"message": f"add {pid}",
               "branch": "appsmith-ai",
               "content": base64.b64encode(f.read_bytes()).decode()}, "PUT")
    github(f"contents/builds/{pid}/.ready", {"message": f"build {pid}", "branch": "appsmith-ai", "content": ""}, "PUT")
    return {"status": "started"}

def cloud_status(pid: str):
    folder_of(pid)
    for run in github("actions/runs?per_page=30")["workflow_runs"]:
        if run["display_title"] == f"build {pid}":
            return {"status": run["conclusion"] or run["status"], "url": run["html_url"]}
    return {"status": "not found yet"}

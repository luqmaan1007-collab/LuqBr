import base64
import json
import os
import secrets
import shutil
import subprocess
import tempfile
from pathlib import Path

from .assets import asset_directory


def run_browser_test(root, target="index.html", timeout=120):
    docker = shutil.which("docker")
    image = os.getenv("LUQMIND_BROWSER_SANDBOX_IMAGE", "mcr.microsoft.com/playwright/python:v1.51.0-noble").strip()
    if not docker:
        return {"executed": False, "status": "unavailable", "message": "Docker is not installed on the LuqMind gateway."}
    root = Path(root).resolve()
    relative = Path(str(target))
    if relative.is_absolute() or ".." in relative.parts:
        raise ValueError("Browser test target must stay inside the project workspace.")
    page_file = (root / relative).resolve()
    if root not in page_file.parents or not page_file.is_file():
        raise ValueError("Browser test target does not exist inside the project workspace.")
    with tempfile.TemporaryDirectory(prefix="luqmind-browser-") as temp:
        output = Path(temp)
        script = output / "browser_test.py"
        script.write_text(
            "import asyncio, json, subprocess, time, sys\n"
            "from playwright.async_api import async_playwright\n"
            "async def main():\n"
            " server=subprocess.Popen([sys.executable,'-m','http.server','8765','--bind','127.0.0.1','--directory','/workspace'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)\n"
            " await asyncio.sleep(1)\n"
            " errors=[]; failed=[]\n"
            " async with async_playwright() as p:\n"
            "  browser=await p.chromium.launch()\n"
            "  page=await browser.new_page(viewport={\"width\":1440,\"height\":900},device_scale_factor=1)\n"
            "  page.on('pageerror',lambda error: errors.append(str(error)[:500]))\n"
            "  page.on('console',lambda message: errors.append(message.text[:500]) if message.type=='error' else None)\n"
            "  page.on('requestfailed',lambda request: failed.append({\"url\":request.url[:300],\"error\":request.failure}))\n"
            "  response=await page.goto('http://127.0.0.1:8765/'+sys.argv[1],wait_until='networkidle',timeout=45000)\n"
            "  await page.screenshot(path='/output/screenshot.png',full_page=True)\n"
            "  result={\"status\":\"passed\" if response and response.status<400 and not errors else \"failed\",\"http_status\":response.status if response else None,\"title\":await page.title(),\"page_errors\":errors[:30],\"failed_requests\":failed[:30],\"screenshot\":\"screenshot.png\"}\n"
            "  print(json.dumps(result)); await browser.close()\n"
            " server.terminate(); server.wait(timeout=5)\n"
            "asyncio.run(main())\n",
            encoding="utf-8"
        )
        command = [
            docker, "run", "--rm", "--network", "none", "--memory", "1g", "--cpus", "2",
            "--pids-limit", "128", "--read-only", "--tmpfs", "/tmp:rw,noexec,nosuid,size=128m",
            "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "--user", str(os.getuid()) + ":" + str(os.getgid()),
            "-v", str(root) + ":/workspace:ro", "-v", str(output) + ":/output:rw",
            image, "python", "/output/browser_test.py", relative.as_posix()
        ]
        try:
            run = subprocess.run(command, capture_output=True, text=True, timeout=max(30, min(int(timeout), 180)), check=False)
        except FileNotFoundError:
            return {"executed": False, "status": "unavailable", "message": "Docker is not installed or its daemon is unavailable."}
        except subprocess.TimeoutExpired:
            return {"executed": True, "status": "timeout", "message": "Browser test exceeded its time limit."}
        if run.returncode != 0:
            return {"executed": True, "status": "failed", "exit_code": run.returncode, "stdout": run.stdout[-8000:], "stderr": run.stderr[-8000:]}
        try:
            result = json.loads(next(line for line in reversed(run.stdout.splitlines()) if line.strip().startswith("{")))
        except Exception:
            return {"executed": True, "status": "failed", "message": "Browser container returned an unreadable test report.", "stdout": run.stdout[-8000:], "stderr": run.stderr[-8000:]}
        screenshot = output / "screenshot.png"
        if screenshot.is_file() and screenshot.stat().st_size <= 8_000_000:
            artifact_id = secrets.token_hex(16)
            shutil.copyfile(screenshot, asset_directory() / (artifact_id + ".png"))
            result["screenshot"] = {"filename": "luqmind-test-screenshot.png", "download": "/v1/artifacts/" + artifact_id + "/luqmind-test-screenshot.png", "preview_data_url": "data:image/png;base64," + base64.b64encode(screenshot.read_bytes()).decode("ascii")}
        result.update({"executed": True, "runtime": "isolated-playwright-docker", "network": "disabled", "workspace_read_only": True})
        return result

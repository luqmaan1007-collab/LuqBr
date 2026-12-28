import os
import shutil
import subprocess
import tempfile
from pathlib import Path

def run_project_tests(root):
    docker = shutil.which("docker")
    image = os.getenv("LUQMIND_PYTHON_SANDBOX_IMAGE", "").strip()
    if not docker or not image:
        return {"executed": False, "status": "unavailable", "message": "Tests were not executed. Configure Docker and LUQMIND_PYTHON_SANDBOX_IMAGE to enable isolated test runs."}
    root = Path(root).resolve()
    command = [docker, "run", "--rm", "--network", "none", "--read-only", "--tmpfs", "/tmp:rw,noexec,nosuid,size=64m", "--memory", "512m", "--cpus", "1", "--pids-limit", "64", "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "-v", str(root) + ":/workspace:rw", "-w", "/workspace", image, "python", "-m", "unittest", "discover", "-v"]
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=90, check=False, env={"PATH": os.getenv("PATH", ""), "PYTHONDONTWRITEBYTECODE": "1"})
    except subprocess.TimeoutExpired:
        return {"executed": True, "status": "timeout", "message": "Tests exceeded 90 seconds."}
    return {"executed": True, "status": "passed" if result.returncode == 0 else "failed", "exit_code": result.returncode, "stdout": result.stdout[-16000:], "stderr": result.stderr[-16000:], "runtime": "isolated-docker-python"}

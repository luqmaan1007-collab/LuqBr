import os
import shutil
import subprocess
import tempfile
from pathlib import Path

def _docker():
    binary = shutil.which("docker")
    if not binary:
        raise RuntimeError("Docker is required for isolated code execution. Install Docker and retry.")
    return binary

def _run_isolated(image, command, files, timeout=20):
    if not image:
        raise RuntimeError("No execution image is configured for this runtime.")
    docker = _docker()
    with tempfile.TemporaryDirectory(prefix="luqmind-exec-") as temp:
        root = Path(temp)
        for name, content in files.items():
            target = root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(content, encoding="utf-8")
        args = [
            docker, "run", "--rm", "--network=none", "--read-only",
            "--memory=192m", "--cpus=0.5", "--pids-limit=32",
            "--cap-drop=ALL", "--security-opt=no-new-privileges",
            "--user=65534:65534", "--tmpfs=/tmp:rw,noexec,nosuid,size=16m",
            "--mount", "type=bind,src=" + str(root) + ",dst=/workspace,readonly",
            "--workdir=/workspace", image
        ] + command
        try:
            result = subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False)
        except subprocess.TimeoutExpired:
            raise RuntimeError("Execution timed out after " + str(timeout) + " seconds.")
        output = (result.stdout or "") + (result.stderr or "")
        return {"exit_code": result.returncode, "output": output[-12000:], "executed": True, "isolated": True}

def execute_luau(source):
    if os.getenv("LUQMIND_ENABLE_LUAU_EXEC", "0") != "1":
        raise RuntimeError("Luau execution is disabled. An administrator must set LUQMIND_ENABLE_LUAU_EXEC=1.")
    if not isinstance(source, str) or not source.strip() or len(source.encode("utf-8")) > 100_000:
        raise ValueError("Provide Luau source up to 100 KB.")
    image = os.getenv("LUQMIND_LUAU_DOCKER_IMAGE", "")
    return _run_isolated(image, ["luau", "/workspace/main.luau"], {"main.luau": source}, timeout=10)

def execute_project_tests(root):
    if os.getenv("LUQMIND_ENABLE_PROJECT_TESTS", "0") != "1":
        raise RuntimeError("Project test execution is disabled. An administrator must set LUQMIND_ENABLE_PROJECT_TESTS=1.")
    image = os.getenv("LUQMIND_PYTHON_TEST_IMAGE", "python:3.12-alpine")
    files = {}
    total = 0
    for path in sorted(Path(root).rglob("*")):
        if path.is_file():
            relative = path.relative_to(root).as_posix()
            data = path.read_bytes()
            total += len(data)
            if len(data) > 200_000 or total > 2_000_000 or len(files) >= 100:
                raise ValueError("Project exceeds isolated test limits.")
            try:
                files[relative] = data.decode("utf-8")
            except UnicodeDecodeError:
                raise ValueError("Only UTF-8 text files can be tested.")
    if not files:
        raise ValueError("Project workspace is empty.")
    return _run_isolated(image, ["python", "-I", "-m", "unittest", "discover", "-v"], files, timeout=30)

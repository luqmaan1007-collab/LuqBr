import ast
import hashlib
import json
from pathlib import Path, PurePosixPath

from .artifact_review import BLOCKED_OUTPUT_EXTENSIONS, BINARY_ONLY_OUTPUT_EXTENSIONS

MAX_FILES = 100
MAX_FILE_BYTES = 200_000
MAX_TOTAL_BYTES = 2_000_000

def workspace_root(base, identity):
    key = hashlib.sha256(str(identity).encode("utf-8")).hexdigest()[:24]
    root = (Path(base).expanduser().resolve() / key).resolve()
    root.mkdir(parents=True, exist_ok=True)
    return root

def safe_path(root, value):
    relative = PurePosixPath(str(value).replace(chr(92), "/"))
    if relative.is_absolute() or not relative.parts or any(part in {"", ".", ".."} for part in relative.parts):
        raise ValueError("Project paths must be relative and cannot contain traversal segments")
    if relative.suffix.lower() in BLOCKED_OUTPUT_EXTENSIONS:
        raise ValueError("This output type is blocked by LuqBot's safe artifact policy.")
    if relative.suffix.lower() in BINARY_ONLY_OUTPUT_EXTENSIONS:
        raise ValueError("Use the reviewed PDF, Excel or learned 3D artifact generator for this binary format.")
    target = (root / str(relative)).resolve()
    if target != root and root not in target.parents:
        raise ValueError("Project path escapes the workspace")
    return target

def write_file(root, path, content):
    if not isinstance(content, str):
        raise ValueError("File content must be text")
    data = content.encode("utf-8")
    if len(data) > MAX_FILE_BYTES:
        raise ValueError("File exceeds 200 KB")
    target = safe_path(root, path)
    existing = sum(1 for item in root.rglob("*") if item.is_file())
    if not target.exists() and existing >= MAX_FILES:
        raise ValueError("Workspace file limit reached")
    total = sum(item.stat().st_size for item in root.rglob("*") if item.is_file() and item != target)
    if total + len(data) > MAX_TOTAL_BYTES:
        raise ValueError("Workspace exceeds 2 MB")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content, encoding="utf-8")
    return {"path": str(PurePosixPath(str(path).replace(chr(92), "/"))), "bytes": len(data), "written": True}

def read_file(root, path):
    target = safe_path(root, path)
    if not target.is_file() or target.stat().st_size > MAX_FILE_BYTES:
        raise ValueError("File not found or exceeds 200 KB")
    return {"path": path, "content": target.read_text(encoding="utf-8")}

def list_files(root):
    files = []
    for item in sorted(root.rglob("*")):
        if item.is_file():
            relative = item.relative_to(root).as_posix()
            files.append({"path": relative, "bytes": item.stat().st_size})
            if len(files) >= MAX_FILES:
                break
    return {"files": files, "file_count": len(files)}

def validate_project(root):
    errors = []
    python_files = list(root.rglob("*.py"))
    for path in python_files:
        try:
            ast.parse(path.read_text(encoding="utf-8"), filename=path.relative_to(root).as_posix())
        except (SyntaxError, UnicodeDecodeError) as exc:
            errors.append({"file": path.relative_to(root).as_posix(), "error": str(exc)})
    test_files = [path.relative_to(root).as_posix() for path in root.rglob("test_*.py")]
    return {
        "valid": not errors,
        "python_files_checked": len(python_files),
        "test_files_found": test_files,
        "errors": errors,
        "execution": "not_run",
        "note": "Static Python syntax validation only. Project code and tests were not executed."
    }

def package_workspace(root, name="luqmind-project"):
    files = {}
    for item in sorted(root.rglob("*")):
        if item.is_file():
            relative = item.relative_to(root).as_posix()
            if item.suffix.lower() in BLOCKED_OUTPUT_EXTENSIONS:
                raise ValueError("Blocked output type found in workspace: " + relative)
            if item.stat().st_size > MAX_FILE_BYTES:
                raise ValueError("File exceeds package file-size limit: " + relative)
            files[relative] = item.read_text(encoding="utf-8")
            if len(files) > MAX_FILES:
                raise ValueError("Workspace exceeds package file limit")
    if not files:
        raise ValueError("Workspace is empty")
    return files

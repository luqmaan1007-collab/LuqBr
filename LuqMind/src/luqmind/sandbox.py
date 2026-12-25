import hashlib
import json
import shlex
from pathlib import Path

class MiniSandbox:
    def __init__(self, root, identity):
        key = hashlib.sha256(str(identity).encode()).hexdigest()[:24]
        self.root = Path(root).expanduser().resolve() / key
        self.root.mkdir(parents=True, exist_ok=True)

    def _path(self, value="."):
        candidate = (self.root / str(value)).resolve()
        if candidate != self.root and self.root not in candidate.parents:
            raise ValueError("Path escapes the isolated sandbox")
        return candidate

    def execute(self, command):
        if not isinstance(command, str) or not command.strip() or len(command) > 2000:
            raise ValueError("Enter a command up to 2000 characters")
        parts = shlex.split(command)
        op = parts[0].lower()
        args = parts[1:]
        if op == "help":
            return {"output": "Commands: help, pwd, ls [path], cat <file>, write <file> <text>, mkdir <path>, rm <file>. No shell, network, processes, or host filesystem access.", "cwd": "/workspace"}
        if op == "pwd":
            return {"output": "/workspace", "cwd": "/workspace"}
        if op == "ls":
            target = self._path(args[0] if args else ".")
            if not target.is_dir():
                raise ValueError("Not a directory")
            names = sorted(p.name + ("/" if p.is_dir() else "") for p in target.iterdir())
            return {"output": "\n".join(names) or "(empty)", "cwd": "/workspace"}
        if op == "cat":
            if len(args) != 1:
                raise ValueError("Usage: cat <file>")
            target = self._path(args[0])
            if not target.is_file() or target.stat().st_size > 200000:
                raise ValueError("File missing or exceeds 200 KB")
            return {"output": target.read_text(encoding="utf-8"), "cwd": "/workspace"}
        if op == "write":
            if len(args) < 2:
                raise ValueError("Usage: write <file> <text>")
            target = self._path(args[0])
            target.parent.mkdir(parents=True, exist_ok=True)
            data = " ".join(args[1:])
            if len(data.encode()) > 200000:
                raise ValueError("File exceeds 200 KB")
            target.write_text(data, encoding="utf-8")
            return {"output": f"Wrote {len(data.encode())} bytes to {args[0]}", "cwd": "/workspace"}
        if op == "mkdir":
            if len(args) != 1:
                raise ValueError("Usage: mkdir <path>")
            self._path(args[0]).mkdir(parents=True, exist_ok=True)
            return {"output": "Directory created", "cwd": "/workspace"}
        if op == "rm":
            if len(args) != 1:
                raise ValueError("Usage: rm <file>")
            target = self._path(args[0])
            if not target.is_file():
                raise ValueError("Only files can be removed")
            target.unlink()
            return {"output": "File removed", "cwd": "/workspace"}
        raise ValueError("Command not allowed. Type help.")

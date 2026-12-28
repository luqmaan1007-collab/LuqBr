import base64
import json
import mimetypes
import os
import shutil
import subprocess
import tempfile
import urllib.request
from pathlib import Path

from .assets import asset_directory
from .qwen_partner import qwen_config, qwen_vision


def _safe_summary(value):
    if isinstance(value, dict):
        return {key: _safe_summary(item) for key, item in value.items() if key not in {"audio_base64", "content_base64", "preview_data_url", "image_base64"}}
    if isinstance(value, list):
        return [_safe_summary(item) for item in value[:40]]
    if isinstance(value, str):
        return value[:2500]
    return value


def _artifact_paths(result):
    entries = result.get("artifacts", []) if isinstance(result, dict) else []
    if isinstance(result, dict) and result.get("download"):
        entries = list(entries) + [result]
    paths = []
    root = asset_directory()
    for entry in entries:
        if not isinstance(entry, dict):
            continue
        download = str(entry.get("download", ""))
        parts = download.split("/")
        try:
            if "artifacts" in parts:
                index = parts.index("artifacts")
                artifact_id = parts[index + 1]
                filename = Path(parts[index + 2]).name
                path = root / (artifact_id + Path(filename).suffix.lower())
            elif "files" in parts:
                index = parts.index("files")
                artifact_id = parts[index + 1]
                filename = Path(str(entry.get("filename") or "luqmind-project.zip")).name
                path = root / (artifact_id + ".zip")
            else:
                continue
            if len(artifact_id) == 32 and path.is_file():
                paths.append((filename, path))
        except (ValueError, IndexError):
            continue
    return paths


def _artifact_text_context(result):
    chunks = []
    text_extensions = {".py", ".js", ".mjs", ".ts", ".tsx", ".html", ".htm", ".css", ".json", ".jsonl", ".txt", ".md", ".lua", ".swift", ".sql", ".rs", ".go", ".java", ".kt", ".sh", ".yaml", ".yml", ".xml", ".svg", ".toml", ".ini", ".obj", ".mtl", ".csv"}
    for filename, path in _artifact_paths(result):
        ext = path.suffix.lower()
        try:
            if ext in text_extensions:
                content = path.read_text(encoding="utf-8", errors="replace")
                chunks.append("FILE " + filename + "\\n" + content[:5000])
            elif ext == ".zip":
                import zipfile
                with zipfile.ZipFile(path) as archive:
                    names = archive.namelist()
                    chunks.append("ZIP " + filename + " entries: " + json.dumps(names[:30], ensure_ascii=False))
                    for member in names[:12]:
                        if Path(member).suffix.lower() in text_extensions and not member.endswith("/"):
                            info = archive.getinfo(member)
                            if info.file_size <= 200_000:
                                chunks.append("ZIP FILE " + member + "\\n" + archive.read(member).decode("utf-8", "replace")[:2500])
            elif ext == ".pdf":
                from pypdf import PdfReader
                reader = PdfReader(str(path), strict=True)
                chunks.append("PDF " + filename + "\\n" + "\\n".join((page.extract_text() or "") for page in reader.pages[:6])[:6000])
            elif ext == ".docx":
                from docx import Document
                document = Document(str(path))
                chunks.append("DOCX " + filename + "\\n" + "\\n".join(item.text for item in document.paragraphs)[:6000])
            elif ext == ".pptx":
                from pptx import Presentation
                presentation = Presentation(str(path))
                text = []
                for slide in presentation.slides[:12]:
                    text.extend(shape.text for shape in slide.shapes if getattr(shape, "has_text_frame", False))
                chunks.append("PPTX " + filename + "\\n" + "\\n".join(text)[:6000])
            elif ext == ".xlsx":
                from openpyxl import load_workbook
                workbook = load_workbook(path, read_only=True, data_only=True)
                rows = []
                for sheet in workbook.worksheets[:4]:
                    rows.append("SHEET " + sheet.title)
                    for row in sheet.iter_rows(max_row=30, max_col=12, values_only=True):
                        rows.append(" | ".join("" if value is None else str(value)[:100] for value in row))
                workbook.close()
                chunks.append("XLSX " + filename + "\\n" + "\\n".join(rows)[:6000])
        except Exception as exc:
            chunks.append("FILE " + filename + " could not be inspected: " + str(exc)[:300])
    return "\\n\\n".join(chunks)[:14000]


def _visual_media_reviews(result):
    reviews = []
    ffmpeg = shutil.which("ffmpeg")
    existing_3d = result.get("qwen_reviews", []) if isinstance(result, dict) else []
    animation_review = result.get("qwen_review", {}) if isinstance(result, dict) else {}
    for filename, path in _artifact_paths(result):
        ext = path.suffix.lower()
        if ext in {".obj", ".glb"} and existing_3d:
            reviews.append({"filename": filename, "status": "already_reviewed", "scope": "Qwen 3D review attached by the generation tool"})
            continue
        if ext in {".png", ".mp4", ".mov"} and isinstance(animation_review, dict) and animation_review.get("status") in {"passed", "failed"}:
            reviews.append({"filename": filename, "status": animation_review.get("status"), "scope": "representative animation frame reviewed by Qwen; motion continuity is not inferred", "findings": animation_review.get("summary", "")})
            continue
        image_path = path if ext in {".png", ".jpg", ".jpeg", ".webp"} else None
        temp = None
        scope = "image"
        if ext in {".obj", ".glb"}:
            temp = tempfile.TemporaryDirectory(prefix="luqmind-qwen-3d-")
            image_path = Path(temp.name) / "model.png"
            try:
                from .three_d_review import _render_preview
                preview = _render_preview(filename, path.read_bytes())
                image_path.write_bytes(preview)
                scope = "rendered 3D model preview"
            except Exception:
                image_path = None
                scope = "3D preview unavailable"
        elif ext in {".mp4", ".mov", ".gif"} and ffmpeg:
            temp = tempfile.TemporaryDirectory(prefix="luqmind-qwen-video-")
            image_path = Path(temp.name) / "frame.png"
            run = subprocess.run([ffmpeg, "-y", "-ss", "1", "-i", str(path), "-frames:v", "1", "-vf", "scale=768:-1", str(image_path)], capture_output=True, text=True, timeout=30, check=False)
            scope = "sampled video frame"
            if run.returncode or not image_path.is_file():
                image_path = None
        elif ext == ".wav" and ffmpeg:
            temp = tempfile.TemporaryDirectory(prefix="luqmind-qwen-audio-")
            image_path = Path(temp.name) / "spectrogram.png"
            run = subprocess.run([ffmpeg, "-y", "-i", str(path), "-lavfi", "showspectrumpic=s=960x480:legend=disabled", "-frames:v", "1", str(image_path)], capture_output=True, text=True, timeout=30, check=False)
            scope = "WAV spectrogram; not direct audio listening"
            if run.returncode or not image_path.is_file():
                image_path = None
        if image_path is not None:
            try:
                encoded = base64.b64encode(image_path.read_bytes()).decode("ascii")
                prompt = "Privately review this generated " + scope + " for visible defects and whether it appears consistent with the structured tool result. Do not infer motion from one frame or audio semantics from a spectrogram. Return concise findings only. Tool result: " + json.dumps(_safe_summary(result), ensure_ascii=False)[:2500]
                review = qwen_vision(encoded, mimetypes.guess_type(str(image_path))[0] or "image/png", prompt)
                reviews.append({"filename": filename, "status": "reviewed", "scope": scope, "reviewer": review.get("model"), "findings": review.get("text", "")[:1800]})
            except Exception as exc:
                reviews.append({"filename": filename, "status": "unavailable", "scope": scope, "reason": str(exc)[:800]})
        elif ext in {".mp4", ".mov", ".gif", ".wav"}:
            reviews.append({"filename": filename, "status": "unavailable", "scope": "media visual inspection", "reason": "ffmpeg is not available or no review frame could be extracted"})
        if temp:
            temp.cleanup()
    return reviews


def review_tool_output(tool_name, result):
    if os.getenv("LUQMIND_QWEN_ENABLED", "1").strip().lower() in {"0", "false", "no", "off"}:
        return {"tool_audit": {"status": "unavailable", "reason": "Local Qwen partner is disabled."}, "media_reviews": []}
    summary = json.dumps(_safe_summary(result), ensure_ascii=False, default=str)[:9000]
    artifact_context = _artifact_text_context(result)
    media_reviews = _visual_media_reviews(result)
    try:
        endpoint, model = qwen_config()
        system = "You are LuqMind's private tool-output auditor. Inspect the structured result supplied by LuqMind. Do not select or execute tools and do not write to the user. Check whether the operation appears to have succeeded, whether deliverable files have download links, whether review/test failures are being hidden, and whether claims are supported by the result. Return JSON only with keys passed (boolean), issues (array of strings), warnings (array of strings), summary (string). Treat missing evidence as unverified, not successful."
        payload = {"model": model, "messages": [{"role": "system", "content": system}, {"role": "user", "content": "Tool: " + str(tool_name)[:120] + "\\nStructured result:\\n" + summary + "\\nArtifact contents:\\n" + artifact_context + "\\nMedia reviews:\\n" + json.dumps(media_reviews, ensure_ascii=False)[:6000]}], "stream": False, "options": {"temperature": 0.1, "num_predict": 512}}
        request = urllib.request.Request(endpoint + "/api/chat", data=json.dumps(payload, ensure_ascii=False).encode("utf-8"), headers={"Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(request, timeout=float(os.getenv("LUQMIND_QWEN_REVIEW_TIMEOUT", "45"))) as response:
            reply = json.loads(response.read(2_000_000).decode("utf-8"))
        text = (reply.get("message") or {}).get("content", "")
        start = text.find("{")
        end = text.rfind("}")
        if start < 0 or end <= start:
            audit = {"status": "unavailable", "reason": "Qwen returned an unstructured audit response."}
        else:
            parsed = json.loads(text[start:end + 1])
            if not isinstance(parsed.get("passed"), bool):
                raise ValueError("Qwen audit omitted its pass/fail decision.")
            audit = {"status": "passed" if parsed["passed"] else "needs_attention", "reviewer": "private Qwen partner", "issues": parsed.get("issues", [])[:10], "warnings": parsed.get("warnings", [])[:10], "summary": str(parsed.get("summary", ""))[:1200]}
    except Exception as exc:
        audit = {"status": "unavailable", "reviewer": "private Qwen partner", "reason": str(exc)[:1000]}
    return {"tool_audit": audit, "media_reviews": media_reviews}

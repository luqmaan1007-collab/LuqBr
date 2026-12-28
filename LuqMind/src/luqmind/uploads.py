import base64
import zipfile
import hashlib
import mimetypes
import secrets
import shutil
import subprocess
from io import BytesIO
from pathlib import Path

from .artifact_review import review_file, BLOCKED_OUTPUT_EXTENSIONS

TEXT_EXTENSIONS = {".txt", ".md", ".py", ".js", ".ts", ".tsx", ".jsx", ".json", ".jsonl", ".yaml", ".yml", ".toml", ".ini", ".lua", ".luau", ".go", ".rs", ".swift", ".html", ".css", ".xml", ".csv", ".log", ".eng", ".sql"}

def _extract_pdf(data):
    try:
        from pypdf import PdfReader
    except ImportError as exc:
        raise ValueError("PDF extraction requires the pypdf package.") from exc
    reader = PdfReader(BytesIO(data), strict=True)
    if len(reader.pages) > 200:
        raise ValueError("PDF uploads are limited to 200 pages.")
    return "\n\n".join((page.extract_text() or "") for page in reader.pages)[:50000]

def _extract_docx(data):
    from docx import Document
    document = Document(BytesIO(data))
    return "\n".join(paragraph.text for paragraph in document.paragraphs)[:50000]

def _extract_pptx(data):
    from pptx import Presentation
    presentation = Presentation(BytesIO(data))
    output = []
    for index, slide in enumerate(presentation.slides, 1):
        output.append("Slide " + str(index))
        output.extend(shape.text for shape in slide.shapes if getattr(shape, "has_text_frame", False) and shape.text)
    return "\n".join(output)[:50000]

def _extract_excel(data):
    try:
        from openpyxl import load_workbook
    except ImportError as exc:
        raise ValueError("Excel extraction requires the openpyxl package.") from exc
    workbook = load_workbook(BytesIO(data), read_only=True, data_only=True)
    output = []
    for sheet in workbook.worksheets[:20]:
        output.append("Sheet: " + sheet.title)
        for row_index, row in enumerate(sheet.iter_rows(values_only=True), 1):
            if row_index > 5000:
                output.append("[sheet truncated at 5000 rows]")
                break
            output.append("\t".join("" if value is None else str(value) for value in row[:100]))
    workbook.close()
    return "\n".join(output)[:50000]


def _inspect_zip(data):
    files = []
    extracted = []
    total_uncompressed = 0
    with zipfile.ZipFile(BytesIO(data)) as archive:
        members = archive.infolist()
        if len(members) > 200:
            raise ValueError("ZIP uploads are limited to 200 entries.")
        for member in members:
            name = member.filename.replace("\\", "/")
            parts = Path(name).parts
            if name.startswith("/") or any(part in {"", ".", ".."} for part in parts):
                raise ValueError("ZIP contains an unsafe path.")
            if member.is_dir():
                continue
            mode = (member.external_attr >> 16) & 0o170000
            if mode == 0o120000:
                raise ValueError("ZIP symbolic links are not accepted.")
            total_uncompressed += member.file_size
            if total_uncompressed > 40_000_000:
                raise ValueError("ZIP expands beyond the 40 MB inspection limit.")
            files.append({"name": name[:240], "bytes": member.file_size})
            if Path(name).suffix.lower() in TEXT_EXTENSIONS and member.file_size <= 500_000 and len(extracted) < 80:
                raw = archive.read(member)
                try:
                    text = raw.decode("utf-8-sig")
                except UnicodeDecodeError:
                    continue
                extracted.append("FILE: " + name + "\n" + text[:12000])
                if sum(len(item) for item in extracted) >= 50000:
                    break
        bad = archive.testzip()
        if bad:
            raise ValueError("ZIP contains a corrupt member: " + bad)
    return {"archive_files": files, "archive_file_count": len(files), "text": "\n\n".join(extracted)[:50000]}

def save_upload(filename, mime_type, encoded, root, identity):
    if not isinstance(filename, str) or not filename.strip() or len(filename) > 180:
        raise ValueError("A valid filename is required")
    if not isinstance(encoded, str) or len(encoded) > 34_000_000:
        raise ValueError("Upload exceeds the 24 MB limit")
    try:
        data = base64.b64decode(encoded, validate=True)
    except Exception as exc:
        raise ValueError("Upload must use valid base64 data") from exc
    if not data or len(data) > 24_000_000:
        raise ValueError("Upload must be between 1 byte and 24 MB")
    safe_name = Path(filename).name
    ext = Path(safe_name).suffix.lower()
    detected = mime_type or mimetypes.guess_type(safe_name)[0] or "application/octet-stream"
    if ext in BLOCKED_OUTPUT_EXTENSIONS:
        raise ValueError("This file type is blocked by LuqBot's safe artifact policy.")
    supported = detected.startswith(("image/", "text/")) or ext in TEXT_EXTENSIONS or ext in {".pdf", ".xlsx", ".xlsm", ".docx", ".pptx", ".obj", ".glb", ".mtl", ".zip"}
    if not supported:
        raise ValueError("Supported uploads are images, text/code, PDF, Excel XLSX/XLSM, Word DOCX and PowerPoint PPTX files.")
    review = review_file(safe_name, data)
    if not review["passed"]:
        raise ValueError("File review rejected this upload: " + ", ".join(review["issues"]))
    folder = Path(root).expanduser() / hashlib.sha256(str(identity).encode()).hexdigest()[:24]
    folder.mkdir(parents=True, exist_ok=True)
    upload_id = secrets.token_hex(16)
    safe_ext = ext[:12] if ext else ".bin"
    target = folder / (upload_id + safe_ext)
    target.write_bytes(data)
    kind = "image" if detected.startswith("image/") else "archive" if ext == ".zip" else "pdf" if ext == ".pdf" else "excel" if ext in {".xlsx", ".xlsm"} else "word" if ext == ".docx" else "presentation" if ext == ".pptx" else "text"
    result = {"id": upload_id, "filename": safe_name, "mime_type": detected, "bytes": len(data), "kind": kind, "download": "/v1/uploads/" + upload_id, "review": review}
    if ext in TEXT_EXTENSIONS or detected.startswith("text/") or detected in {"application/json", "application/xml"}:
        try:
            result["text"] = data.decode("utf-8-sig")[:50000]
        except UnicodeDecodeError:
            result["text"] = ""
    elif ext == ".pdf":
        result["text"] = _extract_pdf(data)
    elif ext in {".xlsx", ".xlsm"}:
        result["text"] = _extract_excel(data)
    elif ext == ".docx":
        result["text"] = _extract_docx(data)
    elif ext == ".pptx":
        result["text"] = _extract_pptx(data)
    elif ext in {".obj", ".mtl"}:
        result["text"] = data.decode("utf-8")[:50000]
    elif ext == ".glb":
        result["text"] = "Binary GLB mesh reviewed. " + str(review["passed"])
    elif ext == ".zip":
        result.update(_inspect_zip(data))
    elif detected.startswith("image/"):
        tesseract = shutil.which("tesseract")
        if tesseract:
            try:
                proc = subprocess.run([tesseract, str(target), "stdout"], check=True, timeout=20, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                result["ocr_text"] = proc.stdout[:12000]
            except Exception:
                result["ocr_text"] = ""
        result["visual_understanding"] = "OCR text is available when extracted; image understanding requires a configured vision model."
    return result

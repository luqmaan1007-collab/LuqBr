import ast
import json
import math
import re
import shutil
import struct
import subprocess
import zipfile
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree

BLOCKED_OUTPUT_EXTENSIONS = {".apk", ".aab", ".xapk", ".exe", ".dmg", ".app", ".appimage", ".iso", ".ipa", ".msi", ".pkg", ".deb", ".rpm", ".pt", ".pth", ".ckpt", ".safetensors", ".onnx", ".gguf", ".tflite", ".mlmodel", ".pb", ".engine", ".plan", ".model", ".appx", ".msix"}
BINARY_ONLY_OUTPUT_EXTENSIONS = {".pdf", ".xlsx", ".xlsm", ".docx", ".pptx", ".png", ".jpg", ".jpeg", ".webp", ".gif", ".glb", ".obj", ".mtl", ".zip", ".wav", ".mp3", ".ogg", ".flac", ".mp4", ".mov", ".avi"}

def _extension(filename):
    return Path(str(filename)).suffix.lower()

def review_code(filename, content):
    issues = []
    text = content if isinstance(content, str) else ""
    ext = _extension(filename)
    if ext in BLOCKED_OUTPUT_EXTENSIONS:
        issues.append("blocked_output_type")
    if not isinstance(content, str):
        issues.append("content_not_text")
    elif ext == ".py":
        try:
            ast.parse(text, filename=str(filename))
        except SyntaxError as exc:
            issues.append("python_syntax:" + str(exc))
    elif ext in {".json", ".jsonl"}:
        try:
            if ext == ".json":
                json.loads(text)
            else:
                for line_number, line in enumerate(text.splitlines(), 1):
                    if line.strip():
                        try:
                            json.loads(line)
                        except json.JSONDecodeError as exc:
                            issues.append("jsonl_line_" + str(line_number) + ":" + str(exc))
        except json.JSONDecodeError as exc:
            issues.append("json_syntax:" + str(exc))
    elif ext in {".xml", ".svg", ".xhtml"}:
        try:
            ElementTree.fromstring(text)
        except ElementTree.ParseError as exc:
            issues.append("xml_syntax:" + str(exc))
    elif ext in {".js", ".mjs", ".cjs"}:
        node = shutil.which("node")
        if node:
            checked = subprocess.run([node, "--check"], input=text, text=True, capture_output=True, timeout=8, check=False)
            if checked.returncode:
                issues.append("javascript_syntax:" + (checked.stderr.strip()[:500] or "syntax check failed"))
    if "\ufffd" in text:
        issues.append("replacement_character")
    if "\x00" in text:
        issues.append("nul_character")
    return {"reviewer": "code", "filename": str(filename), "passed": not issues, "issues": issues, "checks": ["encoding", "format_specific_syntax"]}

def review_file(filename, data):
    if not isinstance(data, bytes):
        raise ValueError("File review requires bytes.")
    ext = _extension(filename)
    issues = []
    if ext in BLOCKED_OUTPUT_EXTENSIONS:
        issues.append("blocked_output_type")
    if not data:
        issues.append("empty_file")
    if ext == ".pdf":
        if not data.startswith(b"%PDF-"):
            issues.append("invalid_pdf_signature")
        else:
            try:
                from pypdf import PdfReader
                reader = PdfReader(BytesIO(data), strict=True)
                if len(reader.pages) > 500:
                    issues.append("pdf_page_limit_exceeded")
            except Exception:
                issues.append("invalid_pdf_structure")
    if ext in {".xlsx", ".xlsm", ".docx", ".pptx"}:
        try:
            with zipfile.ZipFile(BytesIO(data)) as archive:
                names = set(archive.namelist())
                required = {
                    ".xlsx": "xl/workbook.xml",
                    ".xlsm": "xl/workbook.xml",
                    ".docx": "word/document.xml",
                    ".pptx": "ppt/presentation.xml"
                }.get(ext)
                if "[Content_Types].xml" not in names or required not in names:
                    issues.append("invalid_office_package")
                bad = archive.testzip()
                if bad:
                    issues.append("corrupt_zip_member:" + bad)
        except zipfile.BadZipFile:
            issues.append("invalid_excel_zip")
    if ext == ".png" and not data.startswith(b"\x89PNG\r\n\x1a\n"):
        issues.append("invalid_png_signature")
    if ext in {".jpg", ".jpeg"} and not data.startswith(b"\xff\xd8\xff"):
        issues.append("invalid_jpeg_signature")
    if ext == ".wav" and (len(data) < 12 or data[:4] != b"RIFF" or data[8:12] != b"WAVE"):
        issues.append("invalid_wav_signature")
    if ext == ".mp3" and not (data.startswith(b"ID3") or (len(data) > 1 and data[0] == 0xFF and data[1] & 0xE0 == 0xE0)):
        issues.append("invalid_mp3_signature")
    if ext == ".ogg" and not data.startswith(b"OggS"):
        issues.append("invalid_ogg_signature")
    if ext == ".flac" and not data.startswith(b"fLaC"):
        issues.append("invalid_flac_signature")
    if ext in {".mp4", ".mov"} and (len(data) < 12 or data[4:8] != b"ftyp"):
        issues.append("invalid_mp4_container_signature")
    if ext == ".avi" and (len(data) < 12 or data[:4] != b"RIFF" or data[8:12] != b"AVI "):
        issues.append("invalid_avi_signature")
    if ext == ".webp" and (len(data) < 12 or data[:4] != b"RIFF" or data[8:12] != b"WEBP"):
        issues.append("invalid_webp_signature")
    if ext == ".gif" and not data.startswith((b"GIF87a", b"GIF89a")):
        issues.append("invalid_gif_signature")
    if ext == ".zip":
        try:
            with zipfile.ZipFile(BytesIO(data)) as archive:
                bad = archive.testzip()
                if bad:
                    issues.append("corrupt_zip_member:" + bad)
        except zipfile.BadZipFile:
            issues.append("invalid_zip")
    if ext == ".mtl":
        try:
            material_text = data.decode("utf-8")
            if "\\ufffd" in material_text or "\\x00" in material_text:
                issues.append("invalid_mtl_text")
        except UnicodeDecodeError:
            issues.append("invalid_mtl_encoding")
    if ext == ".obj":
        try:
            result = review_obj(data.decode("utf-8"))
            issues.extend(result["issues"])
        except UnicodeDecodeError:
            issues.append("invalid_obj_encoding")
    if ext == ".glb":
        if len(data) < 20:
            issues.append("glb_too_short")
        else:
            magic, version, declared_length = struct.unpack_from("<4sII", data, 0)
            if magic != b"glTF" or version != 2 or declared_length != len(data):
                issues.append("invalid_glb_header")
            else:
                offset = 12
                json_chunk_found = False
                while offset < len(data):
                    if offset + 8 > len(data):
                        issues.append("truncated_glb_chunk_header")
                        break
                    chunk_length, chunk_type = struct.unpack_from("<II", data, offset)
                    offset += 8
                    if chunk_length > len(data) - offset:
                        issues.append("truncated_glb_chunk")
                        break
                    if chunk_type == 0x4E4F534A:
                        json_chunk_found = True
                        try:
                            gltf = json.loads(data[offset:offset + chunk_length].decode("utf-8").rstrip(" \t\r\n\0"))
                            if not isinstance(gltf, dict) or gltf.get("asset", {}).get("version") != "2.0":
                                issues.append("invalid_glb_json_asset")
                        except Exception:
                            issues.append("invalid_glb_json_chunk")
                    offset += chunk_length
                if not json_chunk_found:
                    issues.append("missing_glb_json_chunk")
    known_formats = {".pdf", ".xlsx", ".xlsm", ".docx", ".pptx", ".zip", ".obj", ".glb", ".mtl", ".png", ".jpg", ".jpeg", ".webp", ".gif", ".wav", ".mp3", ".ogg", ".flac", ".mp4", ".mov", ".avi"}
    warnings = [] if ext in known_formats else ["format_specific_validation_unavailable"]
    checks = ["non_empty", "known_signature_if_supported", "container_integrity_if_supported", "blocked_output_policy"]
    return {"reviewer": "file", "filename": str(filename), "bytes": len(data), "passed": not issues, "issues": issues, "warnings": warnings, "checks": checks}

def review_obj(content):
    vertices = []
    faces = []
    issues = []
    for line_number, raw in enumerate(str(content).splitlines(), 1):
        parts = raw.strip().split()
        if not parts or parts[0].startswith("#"):
            continue
        if parts[0] == "v":
            if len(parts) < 4:
                issues.append("vertex_line_" + str(line_number) + "_malformed")
                continue
            try:
                point = [float(value) for value in parts[1:4]]
                if not all(math.isfinite(value) for value in point):
                    raise ValueError()
                vertices.append(point)
            except ValueError:
                issues.append("vertex_line_" + str(line_number) + "_invalid")
        elif parts[0] == "f":
            if len(parts) < 4:
                issues.append("face_line_" + str(line_number) + "_malformed")
                continue
            try:
                indices = [int(value.split("/")[0]) for value in parts[1:]]
                resolved = [index - 1 if index > 0 else len(vertices) + index for index in indices]
                if any(index == 0 or resolved_index < 0 or resolved_index >= len(vertices) for index, resolved_index in zip(indices, resolved)):
                    raise ValueError()
                if len(set(resolved)) < 3:
                    raise ValueError()
                faces.append(indices)
            except ValueError:
                issues.append("face_line_" + str(line_number) + "_invalid_index")
    if len(vertices) < 3:
        issues.append("too_few_vertices")
    if not faces:
        issues.append("no_faces")
    if len(vertices) > 500000 or len(faces) > 500000:
        issues.append("mesh_exceeds_review_limit")
    return {"reviewer": "3d_mesh", "format": "OBJ", "vertex_count": len(vertices), "face_count": len(faces), "passed": not issues, "issues": issues, "checks": ["finite_vertices", "face_indices", "nonempty_geometry"]}

def review_glb(data):
    result = review_file("model.glb", data)
    result["reviewer"] = "3d_mesh"
    result["format"] = "GLB"
    return result

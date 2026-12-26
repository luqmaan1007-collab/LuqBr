import re
import secrets
from io import BytesIO
from pathlib import Path
from xml.sax.saxutils import escape

from .assets import asset_directory, _safe_name
from .artifact_review import review_file

def create_document_asset(name, format_name, content="", rows=None):
    format_name = str(format_name or "").lower().strip()
    if format_name not in {"pdf", "xlsx"}:
        raise ValueError("Supported binary document formats are PDF and XLSX.")
    slug = _safe_name(name or "luqbot-document")
    asset_id = secrets.token_hex(16)
    if format_name == "pdf":
        if not isinstance(content, str) or not content.strip() or len(content.encode("utf-8")) > 100_000:
            raise ValueError("PDF content must contain 1 to 100 KB of text.")
        try:
            from reportlab.lib.pagesizes import A4
            from reportlab.lib.styles import getSampleStyleSheet
            from reportlab.lib.units import mm
            from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer
        except ImportError as exc:
            raise RuntimeError("PDF export requires reportlab.") from exc
        output = BytesIO()
        document = SimpleDocTemplate(output, pagesize=A4, rightMargin=18*mm, leftMargin=18*mm, topMargin=18*mm, bottomMargin=18*mm)
        styles = getSampleStyleSheet()
        story = []
        for line in content.splitlines():
            if line.strip():
                story.append(Paragraph(escape(line), styles["BodyText"]))
                story.append(Spacer(1, 4))
        document.build(story)
        data = output.getvalue()
        filename = slug + ".pdf"
    else:
        if not isinstance(rows, list) or not rows or len(rows) > 10000:
            raise ValueError("Excel rows must be a non-empty array with at most 10,000 rows.")
        try:
            from openpyxl import Workbook
        except ImportError as exc:
            raise RuntimeError("Excel export requires openpyxl.") from exc
        workbook = Workbook(write_only=True)
        sheet = workbook.create_sheet("Data")
        for row in rows:
            if not isinstance(row, (list, tuple)) or len(row) > 100:
                raise ValueError("Each Excel row must be an array with at most 100 cells.")
            sheet.append([value if isinstance(value, (str, int, float, bool, type(None))) else str(value) for value in row])
        output = BytesIO()
        workbook.save(output)
        data = output.getvalue()
        filename = slug + ".xlsx"
    if len(data) > 8_000_000:
        raise ValueError("Generated document exceeds the 8 MB output limit.")
    review = review_file(filename, data)
    if not review["passed"]:
        raise ValueError("Generated document failed file review: " + ", ".join(review["issues"]))
    target = asset_directory() / (asset_id + "." + format_name)
    target.write_bytes(data)
    return {"id": asset_id, "filename": filename, "name": filename, "format": format_name, "mime_type": "application/pdf" if format_name == "pdf" else "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "bytes": len(data), "review": review, "download": "/v1/artifacts/" + asset_id + "/" + filename}

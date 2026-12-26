import secrets
from io import BytesIO

from .assets import asset_directory, _safe_name
from .artifact_review import review_file

def create_document_asset(name, format_name, content="", rows=None):
    format_name = str(format_name or "").lower().strip()
    if format_name not in {"pdf", "xlsx", "docx", "pptx"}:
        raise ValueError("Supported document formats are PDF, XLSX, DOCX and PPTX.")
    slug = _safe_name(name or "luqbot-document")
    asset_id = secrets.token_hex(16)
    if format_name == "pdf":
        if not isinstance(content, str) or not content.strip() or len(content.encode("utf-8")) > 100_000:
            raise ValueError("PDF content must contain 1 to 100 KB of text.")
        from reportlab.lib.pagesizes import A4
        from reportlab.lib.styles import getSampleStyleSheet
        from reportlab.lib.units import mm
        from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer
        from xml.sax.saxutils import escape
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
        mime_type = "application/pdf"
    elif format_name == "xlsx":
        if not isinstance(rows, list) or not rows or len(rows) > 10000:
            raise ValueError("Excel rows must be a non-empty array with at most 10,000 rows.")
        from openpyxl import Workbook
        workbook = Workbook(write_only=True)
        sheet = workbook.create_sheet("Data")
        for row in rows:
            if not isinstance(row, (list, tuple)) or len(row) > 100:
                raise ValueError("Each Excel row must be an array with at most 100 cells.")
            sheet.append([value if isinstance(value, (str, int, float, bool, type(None))) else str(value) for value in row])
        output = BytesIO()
        workbook.save(output)
        data = output.getvalue()
        mime_type = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    elif format_name == "docx":
        if not isinstance(content, str) or not content.strip() or len(content.encode("utf-8")) > 500_000:
            raise ValueError("Word content must contain 1 to 500 KB of text.")
        from docx import Document
        document = Document()
        for index, line in enumerate(content.splitlines()):
            if index == 0:
                document.add_heading(line[:200], level=1)
            elif line.strip():
                document.add_paragraph(line)
        output = BytesIO()
        document.save(output)
        data = output.getvalue()
        mime_type = "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    else:
        if not isinstance(content, str) or not content.strip() or len(content.encode("utf-8")) > 500_000:
            raise ValueError("PowerPoint content must contain 1 to 500 KB of text.")
        from pptx import Presentation
        from pptx.util import Inches
        presentation = Presentation()
        sections = [section.strip() for section in content.split("\n\n") if section.strip()]
        for index, section in enumerate(sections[:100]):
            lines = section.splitlines()
            title = lines[0][:200] if lines else "Slide " + str(index + 1)
            body = "\n".join(lines[1:]) if len(lines) > 1 else ""
            slide = presentation.slides.add_slide(presentation.slide_layouts[1])
            slide.shapes.title.text = title
            slide.placeholders[1].text = body[:5000]
        if not presentation.slides:
            raise ValueError("PowerPoint needs at least one slide.")
        output = BytesIO()
        presentation.save(output)
        data = output.getvalue()
        mime_type = "application/vnd.openxmlformats-officedocument.presentationml.presentation"
    if len(data) > 8_000_000:
        raise ValueError("Generated document exceeds the 8 MB output limit.")
    filename = slug + "." + format_name
    review = review_file(filename, data)
    if not review["passed"]:
        raise ValueError("Generated document failed file review: " + ", ".join(review["issues"]))
    (asset_directory() / (asset_id + "." + format_name)).write_bytes(data)
    return {"id": asset_id, "filename": filename, "name": filename, "format": format_name, "mime_type": mime_type, "bytes": len(data), "review": review, "download": "/v1/artifacts/" + asset_id + "/" + filename}

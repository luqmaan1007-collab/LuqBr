import base64
import os
import tempfile
import unittest
from io import BytesIO

from openpyxl import Workbook
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas

from luqmind.documents import create_document_asset
from luqmind.uploads import save_upload

class DocumentSupportTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.previous = os.environ.get("LUQMIND_ASSET_DIR")
        os.environ["LUQMIND_ASSET_DIR"] = self.temp.name

    def tearDown(self):
        if self.previous is None:
            os.environ.pop("LUQMIND_ASSET_DIR", None)
        else:
            os.environ["LUQMIND_ASSET_DIR"] = self.previous
        self.temp.cleanup()

    def test_create_reviewed_pdf(self):
        result = create_document_asset("test-report", "pdf", "LuqBot PDF test")
        self.assertTrue(result["review"]["passed"])
        self.assertTrue(result["download"].endswith(".pdf"))

    def test_create_reviewed_xlsx(self):
        result = create_document_asset("test-sheet", "xlsx", rows=[["name", "score"], ["Ada", 10]])
        self.assertTrue(result["review"]["passed"])
        self.assertTrue(result["download"].endswith(".xlsx"))

    def test_create_reviewed_docx_and_pptx(self):
        docx = create_document_asset("test-brief", "docx", "Project brief\nFirst paragraph.")
        pptx = create_document_asset("test-slides", "pptx", "Opening slide\nOverview\n\nSecond slide\nNext steps")
        self.assertTrue(docx["review"]["passed"])
        self.assertTrue(pptx["review"]["passed"])
        self.assertTrue(docx["download"].endswith(".docx"))
        self.assertTrue(pptx["download"].endswith(".pptx"))

    def test_pdf_upload_extracts_text(self):
        output = BytesIO()
        pdf = canvas.Canvas(output, pagesize=A4)
        pdf.drawString(40, 800, "LuqBot PDF upload")
        pdf.save()
        data = output.getvalue()
        result = save_upload("input.pdf", "application/pdf", base64.b64encode(data).decode(), self.temp.name, "test-user")
        self.assertIn("LuqBot PDF upload", result["text"])

    def test_excel_upload_extracts_cells(self):
        workbook = Workbook()
        sheet = workbook.active
        sheet.append(["name", "score"])
        sheet.append(["Ada", 10])
        output = BytesIO()
        workbook.save(output)
        result = save_upload("input.xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", base64.b64encode(output.getvalue()).decode(), self.temp.name, "test-user")
        self.assertIn("Ada", result["text"])
        self.assertIn("10", result["text"])

if __name__ == "__main__":
    unittest.main()

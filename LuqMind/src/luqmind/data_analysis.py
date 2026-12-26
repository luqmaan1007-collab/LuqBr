import csv
import io
import math
from collections import Counter

def analyze_csv_text(csv_text, max_rows=5000):
    if not isinstance(csv_text, str) or not csv_text.strip():
        raise ValueError("Provide CSV text to analyze.")
    if len(csv_text.encode("utf-8")) > 2_000_000:
        raise ValueError("CSV text must be 2 MB or smaller.")
    reader = csv.DictReader(io.StringIO(csv_text))
    columns = reader.fieldnames or []
    if not columns:
        raise ValueError("The CSV needs a header row.")
    rows = []
    for row in reader:
        rows.append(row)
        if len(rows) > max_rows:
            raise ValueError("CSV exceeds the 5,000 row analysis limit.")
    if not rows:
        raise ValueError("The CSV has headers but no data rows.")
    summary = []
    numeric_columns = []
    for column in columns[:100]:
        values = [str(row.get(column, "") or "").strip() for row in rows]
        present = [value for value in values if value]
        numeric = []
        for value in present:
            try:
                number = float(value.replace(",", ""))
                if math.isfinite(number):
                    numeric.append(number)
            except ValueError:
                pass
        missing = len(values) - len(present)
        if present and len(numeric) / len(present) >= 0.8:
            numeric_columns.append(column)
            mean = sum(numeric) / len(numeric)
            ordered = sorted(numeric)
            middle = len(ordered) // 2
            median = ordered[middle] if len(ordered) % 2 else (ordered[middle - 1] + ordered[middle]) / 2
            summary.append({"column": column, "type": "number", "count": len(numeric), "missing": missing, "min": min(numeric), "max": max(numeric), "mean": mean, "median": median, "sum": sum(numeric)})
        else:
            counts = Counter(present)
            summary.append({"column": column, "type": "text", "count": len(present), "missing": missing, "unique": len(counts), "top_values": [{"value": key, "count": count} for key, count in counts.most_common(5)]})
    chart_data = []
    for column in numeric_columns[:5]:
        points = []
        for index, row in enumerate(rows[:100]):
            raw = str(row.get(column, "") or "").strip()
            try:
                value = float(raw.replace(",", ""))
                if math.isfinite(value):
                    points.append({"x": str(index + 1), "y": value})
            except ValueError:
                pass
        chart_data.append({"column": column, "points": points})
    return {"kind": "csv_analysis", "rows": len(rows), "columns": len(columns), "column_summary": summary, "chart_data": chart_data, "sample_rows": rows[:10], "truncated": len(rows) >= max_rows}

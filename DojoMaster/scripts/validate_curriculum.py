import json
from pathlib import Path
p=Path(__file__).resolve().parents[1]/"Resources"/"Curriculum.json"
d=json.loads(p.read_text(encoding="utf-8")); s=d["sections"]
assert len(s)==500, f"Expected 500 sections, got {len(s)}"
assert all(len(x["lessons"])==5 for x in s), "Every section must have exactly five lessons"
ids=[l["id"] for x in s for l in x["lessons"]]
assert len(ids)==2500 and len(set(ids))==2500, "Expected 2500 unique lessons"
assert len({x["id"] for x in s})==500, "Duplicate section IDs"
assert {x["courseId"] for x in s}=={"kickboxing","boxing","bjj","muaythai","taekwondo","karate","fundamentals"}
assert {x["level"] for x in s}=={"Beginner","Intermediate","Advanced"}
print(f"Curriculum valid: {len(s)} sections, {len(ids)} lessons, exactly five lessons per section.")

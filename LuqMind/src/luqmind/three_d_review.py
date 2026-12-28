import json
import math
import re

from .qwen_partner import qwen_chat


def _obj_summary(content):
    vertices = []
    faces = 0
    objects = []
    materials = []
    for line in str(content).splitlines():
        parts = line.strip().split()
        if not parts:
            continue
        if parts[0] == "v" and len(parts) >= 4:
            try:
                point = [float(value) for value in parts[1:4]]
                if all(math.isfinite(value) for value in point):
                    vertices.append(point)
            except ValueError:
                pass
        elif parts[0] == "f":
            faces += 1
        elif parts[0] == "o" and len(parts) > 1:
            objects.append(" ".join(parts[1:])[:100])
        elif parts[0] == "usemtl" and len(parts) > 1:
            materials.append(" ".join(parts[1:])[:100])
    if vertices:
        bounds = [{"min": min(point[i] for point in vertices), "max": max(point[i] for point in vertices)} for i in range(3)]
    else:
        bounds = []
    return {"format": "OBJ", "vertices": len(vertices), "faces": faces, "bounds_xyz": bounds, "objects": objects[:30], "materials": materials[:30]}


def review_3d_with_qwen(prompt, filename, obj_text=None, glb_bytes=None):
    if obj_text is not None:
        summary = _obj_summary(obj_text)
    elif glb_bytes is not None:
        summary = {"format": "GLB", "bytes": len(glb_bytes), "header": glb_bytes[:4].decode("ascii", "replace"), "version": int.from_bytes(glb_bytes[4:8], "little") if len(glb_bytes) >= 8 else None}
    else:
        raise ValueError("A model payload is required for Qwen review.")
    messages = [
        {"role": "system", "content": "You are LuqMind's private 3D quality reviewer. Review the model against the user's exact description. You do not speak to the user. Return only JSON with keys: passed (boolean), match_score (integer 0-100), matches (array of concise strings), missing (array of concise strings), quality_issues (array of concise strings), summary (string). Be conservative. Do not claim to see visual details that are absent from the supplied model metadata. If metadata is insufficient to confirm the requested shape or visual appearance, set passed false and explain that visual inspection is still required. A structurally valid but semantically mismatched model must fail."},
        {"role": "user", "content": "Original user description:\n" + str(prompt)[:6000] + "\n\nGenerated file: " + str(filename) + "\nModel facts:\n" + json.dumps(summary, ensure_ascii=False)[:12000] + "\n\nAssess whether this model can be verified as matching the description. Return only the requested JSON."}
    ]
    raw = qwen_chat(messages, max_tokens=500)
    match = re.search(r"\{.*\}", raw, re.DOTALL)
    if not match:
        return {"reviewer": "qwen2.5vl:3b", "status": "inconclusive", "passed": False, "reason": "Qwen returned a non-JSON review.", "raw": raw[:2000], "model_facts": summary}
    try:
        review = json.loads(match.group(0))
    except json.JSONDecodeError:
        return {"reviewer": "qwen2.5vl:3b", "status": "inconclusive", "passed": False, "reason": "Qwen returned malformed review JSON.", "raw": raw[:2000], "model_facts": summary}
    passed = review.get("passed") is True
    score = review.get("match_score")
    if isinstance(score, bool) or not isinstance(score, int):
        score = 0
        passed = False
    return {
        "reviewer": "qwen2.5vl:3b",
        "status": "passed" if passed else "failed",
        "passed": passed,
        "match_score": max(0, min(100, score)),
        "matches": review.get("matches", [])[:12] if isinstance(review.get("matches"), list) else [],
        "missing": review.get("missing", [])[:12] if isinstance(review.get("missing"), list) else [],
        "quality_issues": review.get("quality_issues", [])[:12] if isinstance(review.get("quality_issues"), list) else [],
        "summary": str(review.get("summary", ""))[:2000],
        "model_facts": summary
    }

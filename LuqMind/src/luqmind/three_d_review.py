import base64
import json
import math
import os
import re
import secrets
import shutil
import subprocess
import tempfile
from pathlib import Path

from .assets import asset_directory
from .qwen_partner import qwen_chat, qwen_vision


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


def _render_preview(filename, model_bytes):
    docker = shutil.which("docker")
    if not docker:
        raise RuntimeError("Docker is unavailable for isolated 3D rendering.")
    image = os.getenv("LUQMIND_BLENDER_SANDBOX_IMAGE", "framefactory/blender:4.3.2").strip()
    with tempfile.TemporaryDirectory(prefix="luqmind-3d-review-") as temp:
        root = Path(temp)
        model = root / Path(filename).name
        output = root / "preview.png"
        script = root / "render.py"
        model.write_bytes(model_bytes)
        script.write_text(
            "import bpy, math, sys\n"
            "from mathutils import Vector\n"
            "args=sys.argv[sys.argv.index('--')+1:]\n"
            "source= args[0]; target=args[1]\n"
            "bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)\n"
            "if source.lower().endswith('.glb'): bpy.ops.import_scene.gltf(filepath=source)\n"
            "else:\n"
            " try: bpy.ops.wm.obj_import(filepath=source)\n"
            " except Exception: bpy.ops.import_scene.obj(filepath=source)\n"
            "meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']\n"
            "if not meshes: raise RuntimeError('No mesh geometry found')\n"
            "points=[o.matrix_world @ Vector(corner) for o in meshes for corner in o.bound_box]\n"
            "minimum=Vector((min(p.x for p in points),min(p.y for p in points),min(p.z for p in points)))\n"
            "maximum=Vector((max(p.x for p in points),max(p.y for p in points),max(p.z for p in points)))\n"
            "center=(minimum+maximum)/2; extent=max(maximum.x-minimum.x,maximum.y-minimum.y,maximum.z-minimum.z,0.1)\n"
            "bpy.ops.object.camera_add(location=center+Vector((extent*2.8,-extent*3.4,extent*2.5)))\n"
            "camera=bpy.context.object; camera.rotation_euler=(center-camera.location).to_track_quat('-Z','Y').to_euler(); camera.data.lens=50; bpy.context.scene.camera=camera\n"
            "bpy.ops.object.light_add(type='AREA',location=center+Vector((extent*1.5,-extent*2,extent*3)))\n"
            "light=bpy.context.object; light.data.energy=1800; light.data.shape='DISK'; light.data.size=extent*2\n"
            "scene=bpy.context.scene; scene.render.engine='CYCLES'; scene.cycles.device='CPU'; scene.cycles.samples=16; scene.render.resolution_x=1024; scene.render.resolution_y=768; scene.render.resolution_percentage=100\n"
            "scene.world.color=(0.12,0.12,0.12); scene.render.image_settings.file_format='PNG'; scene.render.filepath=target\n"
            "bpy.ops.render.render(write_still=True)\n",
            encoding="utf-8"
        )
        command = [
            docker, "run", "--rm", "--network", "none", "--memory", "2g", "--cpus", "2",
            "--pids-limit", "128", "--read-only", "--tmpfs", "/tmp:rw,noexec,nosuid,size=256m",
            "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "-e", "HOME=/tmp", "-e", "XDG_CONFIG_HOME=/tmp/.config", "-e", "XDG_CACHE_HOME=/tmp/.cache",
            "-v", str(root) + ":/io:rw", image, "blender", "--background", "--python", "/io/render.py", "--", "/io/" + model.name, "/io/preview.png"
        ]
        run = subprocess.run(command, capture_output=True, text=True, timeout=180, check=False)
        if run.returncode != 0 or not output.is_file() or output.stat().st_size > 8_000_000:
            raise RuntimeError("Isolated Blender preview failed: " + run.stderr[-2000:])
        return output.read_bytes()


def _parse_review(raw):
    match = re.search(r"\{.*\}", raw, re.DOTALL)
    if not match:
        raise ValueError("Qwen returned a non-JSON model review.")
    result = json.loads(match.group(0))
    score = result.get("match_score")
    if isinstance(score, bool) or not isinstance(score, int):
        raise ValueError("Qwen review did not include a numeric match score.")
    if not isinstance(result.get("passed"), bool):
        raise ValueError("Qwen review did not include a pass/fail decision.")
    return {
        "passed": result["passed"] and score >= 75,
        "match_score": max(0, min(100, score)),
        "matches": result.get("matches", [])[:12] if isinstance(result.get("matches"), list) else [],
        "missing": result.get("missing", [])[:12] if isinstance(result.get("missing"), list) else [],
        "quality_issues": result.get("quality_issues", [])[:12] if isinstance(result.get("quality_issues"), list) else [],
        "summary": str(result.get("summary", ""))[:2000]
    }


def review_3d_with_qwen(prompt, filename, obj_text=None, glb_bytes=None):
    if obj_text is not None:
        summary = _obj_summary(obj_text)
        model_bytes = obj_text.encode("utf-8")
    elif glb_bytes is not None:
        summary = {"format": "GLB", "bytes": len(glb_bytes), "header": glb_bytes[:4].decode("ascii", "replace"), "version": int.from_bytes(glb_bytes[4:8], "little") if len(glb_bytes) >= 8 else None}
        model_bytes = glb_bytes
    else:
        raise ValueError("A model payload is required for Qwen review.")
    preview = _render_preview(filename, model_bytes)
    artifact_id = secrets.token_hex(16)
    (asset_directory() / (artifact_id + ".png")).write_bytes(preview)
    preview_artifact = {"filename": "3d-model-review.png", "download": "/v1/artifacts/" + artifact_id + "/3d-model-review.png", "preview_data_url": "data:image/png;base64," + base64.b64encode(preview).decode("ascii")}
    visual_prompt = (
        "You are LuqMind's private 3D quality reviewer. Inspect this rendered 3D model image and compare it with the user's exact description. "
        "Return only JSON with keys passed (boolean), match_score (integer 0-100), matches (array), missing (array), quality_issues (array), summary (string). "
        "Fail if a requested major feature is absent, the model is malformed, mostly empty, badly framed, or visibly unlike the description. "
        "Do not assume unseen features. User description: " + str(prompt)[:1800] +
        "\nModel file: " + str(filename) + "\nGeometry metadata: " + json.dumps(summary, ensure_ascii=False)[:1000]
    )
    try:
        vision = qwen_vision(base64.b64encode(preview).decode("ascii"), "image/png", visual_prompt)
        review = _parse_review(vision["text"])
    except Exception as exc:
        return {"reviewer": "qwen2.5vl:3b", "status": "unavailable", "passed": False, "reason": str(exc)[:1500], "visual_inspection": False, "preview": preview_artifact, "model_facts": summary}
    return {
        "reviewer": vision.get("model", "qwen2.5vl:3b"),
        "status": "passed" if review["passed"] else "failed",
        **review,
        "visual_inspection": True,
        "preview": preview_artifact,
        "model_facts": summary
    }

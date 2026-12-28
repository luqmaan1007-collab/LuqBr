import base64
import json
import os
import re
import secrets
import shutil
import subprocess
import tempfile
from pathlib import Path

from .assets import asset_directory
from .artifact_review import review_file, review_glb
from .qwen_partner import qwen_vision

MAX_ANIMATION_BYTES = 80_000_000


def _blender_script(scene_script, duration, fps):
    return (
        "import bpy, runpy\n"
        "scene=bpy.context.scene\n"
        "scene.render.fps=" + str(fps) + "\n"
        "scene.frame_start=1\n"
        "scene.frame_end=" + str(max(2, round(duration * fps))) + "\n"
        "runpy.run_path('/io/scene.py', run_name='__main__')\n"
        "scene=bpy.context.scene\n"
        "animated=any(o.animation_data and (o.animation_data.action or len(o.animation_data.nla_tracks)>0) for o in scene.objects)\n"
        "if not animated: raise RuntimeError('Scene script did not create any keyframed animation')\n"
        "if scene.camera is None:\n"
        " bpy.ops.object.camera_add(location=(7,-9,6))\n"
        " camera=bpy.context.object\n"
        " camera.rotation_euler=(1.05,0,0.68)\n"
        " scene.camera=camera\n"
        "if not any(o.type=='LIGHT' for o in scene.objects):\n"
        " bpy.ops.object.light_add(type='AREA', location=(4,-4,7))\n"
        " light=bpy.context.object; light.data.energy=1600; light.data.shape='DISK'; light.data.size=6\n"
        "scene.render.resolution_x=1280; scene.render.resolution_y=720; scene.render.resolution_percentage=100\n"
        "scene.render.image_settings.file_format='PNG'\n"
        "scene.render.filepath='/io/preview.png'\n"
        "scene.frame_set(max(1, (scene.frame_start+scene.frame_end)//2))\n"
        "bpy.ops.render.render(write_still=True)\n"
        "scene.render.image_settings.file_format='FFMPEG'\n"
        "scene.render.ffmpeg.format='MPEG4'; scene.render.ffmpeg.codec='H264'; scene.render.ffmpeg.constant_rate_factor='MEDIUM'\n"
        "scene.render.filepath='/io/animation.mp4'\n"
        "scene.frame_set(scene.frame_start)\n"
        "bpy.ops.render.render(animation=True)\n"
        "bpy.ops.wm.save_as_mainfile(filepath='/io/animation.blend')\n"
        "bpy.ops.export_scene.gltf(filepath='/io/animation.glb', export_format='GLB', export_animations=True)\n"
    )


def generate_animation(prompt, scene_script, duration=5.0, fps=24, name="luqmind-animation"):
    prompt = str(prompt or "").strip()
    scene_script = str(scene_script or "")
    if not prompt or len(prompt) > 5000:
        raise ValueError("Animation prompt must contain 1 to 5000 characters.")
    if not scene_script.strip() or len(scene_script) > 60000:
        raise ValueError("A Blender Python scene script of 1 to 60000 characters is required.")
    try:
        duration = max(1.0, min(float(duration), 15.0))
        fps = max(12, min(int(fps), 30))
    except (TypeError, ValueError):
        raise ValueError("Animation duration or frame rate is invalid.")
    docker = shutil.which("docker")
    if not docker:
        raise RuntimeError("Docker is required for isolated animation generation.")
    image = os.getenv("LUQMIND_BLENDER_SANDBOX_IMAGE", "framefactory/blender:4.3.2").strip()
    with tempfile.TemporaryDirectory(prefix="luqmind-animation-") as temp:
        root = Path(temp)
        (root / "scene.py").write_text(scene_script, encoding="utf-8")
        (root / "run.py").write_text(_blender_script(scene_script, duration, fps), encoding="utf-8")
        command = [
            docker, "run", "--rm", "--network", "none", "--memory", "3g", "--cpus", "3",
            "--pids-limit", "128", "--read-only", "--tmpfs", "/tmp:rw,noexec,nosuid,size=512m",
            "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "-e", "HOME=/tmp",
            "-e", "XDG_CONFIG_HOME=/tmp/.config", "-e", "XDG_CACHE_HOME=/tmp/.cache",
            "-v", str(root) + ":/io:rw", image, "blender", "--background", "--python", "/io/run.py"
        ]
        try:
            run = subprocess.run(command, capture_output=True, text=True, timeout=360, check=False)
        except subprocess.TimeoutExpired:
            raise RuntimeError("Animation render exceeded the 360 second limit.") from None
        if run.returncode:
            raise RuntimeError("Isolated Blender animation failed: " + run.stderr[-2500:])
        expected = ["animation.mp4", "animation.glb", "preview.png", "animation.blend"]
        missing = [filename for filename in expected if not (root / filename).is_file()]
        if missing:
            raise RuntimeError("Blender did not produce required animation files: " + ", ".join(missing))
        asset_root = asset_directory()
        asset_root.mkdir(parents=True, exist_ok=True)
        artifacts = []
        reviews = []
        safe_name = Path(str(name or "luqmind-animation")).stem or "luqmind-animation"
        for filename in expected:
            raw = (root / filename).read_bytes()
            if not raw or len(raw) > MAX_ANIMATION_BYTES:
                raise ValueError("Generated animation artifact is empty or exceeds 80 MB: " + filename)
            if filename.endswith(".glb"):
                review = review_glb(raw)
            elif filename.endswith(".blend"):
                review = {"reviewer": "blender", "filename": filename, "passed": raw.startswith(b"BLENDER"), "issues": [] if raw.startswith(b"BLENDER") else ["invalid_blend_signature"]}
            else:
                review = review_file(filename, raw)
            if not review.get("passed"):
                raise ValueError("Animation artifact failed structural review: " + filename + " " + json.dumps(review.get("issues", [])))
            artifact_id = secrets.token_hex(16)
            (asset_root / (artifact_id + Path(filename).suffix)).write_bytes(raw)
            artifact = {"filename": safe_name + Path(filename).suffix, "download": "/v1/artifacts/" + artifact_id + "/" + safe_name + Path(filename).suffix, "format": Path(filename).suffix[1:].upper(), "bytes": len(raw), "review": review}
            if filename == "preview.png":
                artifact["preview_data_url"] = "data:image/png;base64," + base64.b64encode(raw).decode("ascii")
            artifacts.append(artifact)
            reviews.append(review)
        preview = (root / "preview.png").read_bytes()
        visual_prompt = "Privately review this animation preview frame against the requested animation. Return JSON only with passed boolean, match_score integer 0-100, matches array, missing array, quality_issues array, and summary string. Do not claim motion is visible from a single frame; assess visual subject and composition only. User request: " + prompt[:1800]
        try:
            vision = qwen_vision(base64.b64encode(preview).decode("ascii"), "image/png", visual_prompt)
            raw_review = vision.get("text", "")
            match = re.search(r"\\{.*\\}", raw_review, re.DOTALL)
            if not match:
                raise ValueError("Qwen returned an unstructured animation review.")
            parsed = json.loads(match.group(0))
            score = parsed.get("match_score", 0)
            passed = parsed.get("passed") is True and isinstance(score, int) and not isinstance(score, bool) and score >= 75
            qwen_review = {"status": "passed" if passed else "failed", "model": vision.get("model", "qwen2.5vl:3b"), "passed": passed, "match_score": score if isinstance(score, int) else 0, "matches": parsed.get("matches", [])[:12], "missing": parsed.get("missing", [])[:12], "quality_issues": parsed.get("quality_issues", [])[:12], "summary": str(parsed.get("summary", ""))[:1800], "visual_scope": "representative frame; motion continuity is not inferred"}
        except Exception as exc:
            qwen_review = {"status": "unavailable", "reason": str(exc)[:1200], "visual_scope": "not reviewed"}
        return {"prompt": prompt, "generator": "Blender isolated local animation pipeline", "duration_seconds": duration, "fps": fps, "artifacts": artifacts, "qwen_review": qwen_review, "approved": qwen_review.get("status") == "passed", "note": "GLB contains the exported animation for compatible game and app engines. MP4 is the rendered preview. Qwen inspects a representative frame; the frame review does not certify motion continuity."}

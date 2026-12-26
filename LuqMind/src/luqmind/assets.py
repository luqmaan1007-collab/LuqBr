import json
import os
import re
import secrets
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path, PurePosixPath

from .artifact_review import BLOCKED_OUTPUT_EXTENSIONS, BINARY_ONLY_OUTPUT_EXTENSIONS, review_code, review_file

def asset_directory():
    path = Path(os.getenv("LUQMIND_ASSET_DIR", "artifacts/assets")).expanduser()
    path.mkdir(parents=True, exist_ok=True)
    return path

def _safe_name(value):
    name = re.sub(r"[^a-zA-Z0-9_-]+", "-", str(value).strip()).strip("-_").lower()
    return (name or "luqmind-asset")[:64]

def _save_zip(asset_id, files, metadata=None):
    root = asset_directory()
    archive = root / (asset_id + ".zip")
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=8) as bundle:
        for name, content in files.items():
            bundle.writestr(name, content)
        if metadata is not None:
            bundle.writestr("luqmind-asset.json", json.dumps(metadata, indent=2))
    return archive

def package_project(files, name="luqmind-project"):
    if not isinstance(files, dict) or not files or len(files) > 100:
        raise ValueError("files must be a non-empty object with at most 100 files")
    normalized = {}
    total = 0
    for filename, content in files.items():
        path = PurePosixPath(str(filename).replace("\\", "/"))
        if path.is_absolute() or not path.parts or any(part in {"", ".", ".."} for part in path.parts):
            raise ValueError("File paths must be relative and cannot contain traversal segments")
        if path.suffix.lower() in BLOCKED_OUTPUT_EXTENSIONS:
            raise ValueError("This output type is blocked by LuqBot safe artifact policy.")
        if path.suffix.lower() in BINARY_ONLY_OUTPUT_EXTENSIONS:
            raise ValueError("Binary PDF, Excel and 3D files must use their reviewed artifact generators.")
        if not isinstance(content, str):
            raise ValueError("Each file content must be text")
        review = review_code(str(path), content)
        if not review["passed"]:
            raise ValueError("ZIP file failed code/file review before packaging: " + str(path) + ": " + ", ".join(review["issues"]))
        encoded = content.encode("utf-8")
        total += len(encoded)
        if len(encoded) > 500_000 or total > 2_000_000:
            raise ValueError("Project text files exceed the 2 MB package limit")
        normalized[str(path)] = encoded.decode("utf-8")
    asset_id = secrets.token_hex(16)
    archive = _save_zip(asset_id, normalized, {"name": _safe_name(name), "file_count": len(normalized), "format": "zip"})
    review = review_file("project.zip", archive.read_bytes())
    if not review["passed"]:
        archive.unlink(missing_ok=True)
        raise ValueError("Generated ZIP failed file review: " + ", ".join(review["issues"]))
    return {"id": asset_id, "name": _safe_name(name), "file_count": len(normalized), "bytes": archive.stat().st_size, "review": review, "download": "/v1/files/" + asset_id}

def _validate_mesh(mesh):
    if not isinstance(mesh, dict):
        raise ValueError("mesh must be an object")
    vertices = mesh.get("vertices")
    faces = mesh.get("faces")
    if not isinstance(vertices, list) or not 3 <= len(vertices) <= 50000:
        raise ValueError("mesh.vertices must contain between 3 and 50000 points")
    if not isinstance(faces, list) or not 1 <= len(faces) <= 50000:
        raise ValueError("mesh.faces must contain between 1 and 50000 polygons")
    checked_vertices = []
    for vertex in vertices:
        if not isinstance(vertex, (list, tuple)) or len(vertex) != 3:
            raise ValueError("Each vertex must have three coordinates")
        point = [float(value) for value in vertex]
        if any(abs(value) > 10000 for value in point):
            raise ValueError("Mesh coordinates must be within +/-10000 units")
        checked_vertices.append(point)
    checked_faces = []
    for face in faces:
        if not isinstance(face, (list, tuple)) or len(face) < 3 or len(face) > 128:
            raise ValueError("Each polygon must have between 3 and 128 vertex indices")
        indices = [int(value) for value in face]
        if any(index < 0 or index >= len(checked_vertices) for index in indices):
            raise ValueError("Polygon index references a missing vertex")
        checked_faces.append(indices)
    return checked_vertices, checked_faces


def generate_polygon_mesh(prompt, preset=None):
    raise RuntimeError("Procedural 3D generation is disabled. Use the configured external 3D provider and review its OBJ/GLB output.")
    text = str(prompt).lower()
    mode = str(preset or "").lower()
    if mode in {"", "procedural"}:
        if any(word in text for word in ("sword", "blade", "weapon")):
            mode = "sword"
        elif any(word in text for word in ("tree", "plant", "forest")):
            mode = "tree"
        elif any(word in text for word in ("crystal", "gem", "diamond")):
            mode = "crystal"
        elif any(word in text for word in ("character", "person", "robot", "avatar")):
            mode = "character"
        elif "low" in text:
            mode = "low_poly"
        else:
            mode = "procedural"
    vertices = []
    faces = []
    def box(center, size):
        cx, cy, cz = center
        sx, sy, sz = [value / 2 for value in size]
        base = len(vertices)
        vertices.extend([
            [cx-sx,cy-sy,cz-sz],[cx+sx,cy-sy,cz-sz],[cx+sx,cy+sy,cz-sz],[cx-sx,cy+sy,cz-sz],
            [cx-sx,cy-sy,cz+sz],[cx+sx,cy-sy,cz+sz],[cx+sx,cy+sy,cz+sz],[cx-sx,cy+sy,cz+sz]
        ])
        faces.extend([[base+i for i in face] for face in [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]])
    def sphere(center, scale, segments=16, rings=10):
        cx, cy, cz = center
        rx, ry, rz = scale
        base = len(vertices)
        vertices.append([cx,cy+ry,cz])
        for ring in range(1, rings):
            phi = 3.141592653589793 * ring / rings
            for segment in range(segments):
                theta = 2 * 3.141592653589793 * segment / segments
                vertices.append([cx+rx*__import__("math").sin(phi)*__import__("math").cos(theta),cy+ry*__import__("math").cos(phi),cz+rz*__import__("math").sin(phi)*__import__("math").sin(theta)])
        bottom = len(vertices)
        vertices.append([cx,cy-ry,cz])
        for segment in range(segments):
            nxt = (segment + 1) % segments
            faces.append([base, base+1+segment, base+1+nxt])
        for ring in range(rings-2):
            start = base + 1 + ring*segments
            next_start = start + segments
            for segment in range(segments):
                nxt = (segment + 1) % segments
                faces.append([start+segment,next_start+segment,next_start+nxt,start+nxt])
        last = base + 1 + (rings-2)*segments
        for segment in range(segments):
            nxt = (segment + 1) % segments
            faces.append([last+segment,bottom,last+nxt])
    def cylinder(center, radius, depth, segments=12, top_radius=None):
        import math
        cx, cy, cz = center
        top_radius = radius if top_radius is None else top_radius
        base = len(vertices)
        for y, rad in ((cy-depth/2,radius),(cy+depth/2,top_radius)):
            for i in range(segments):
                angle = 2 * math.pi * i / segments
                vertices.append([cx+rad*math.cos(angle),y,cz+rad*math.sin(angle)])
        faces.append([base+i for i in range(segments-1,-1,-1)])
        faces.append([base+segments+i for i in range(segments)])
        for i in range(segments):
            nxt = (i+1) % segments
            faces.append([base+i,base+nxt,base+segments+nxt,base+segments+i])
    if mode == "sword":
        box((0,0,0),(0.16,0.65,0.2))
        box((0,0.48,0),(0.95,0.12,0.24))
        sphere((0,-0.43,0),(0.16,0.16,0.16),12,6)
        base = len(vertices)
        vertices.extend([[-0.22,0.55,-0.035],[0.22,0.55,-0.035],[0.12,2.25,-0.035],[0,2.7,-0.035],[-0.12,2.25,-0.035],[-0.22,0.55,0.035],[0.22,0.55,0.035],[0.12,2.25,0.035],[0,2.7,0.035],[-0.12,2.25,0.035]])
        faces.extend([[base+i for i in face] for face in [(0,1,2,3,4),(5,9,8,7,6),(0,5,6,1),(1,6,7,2),(2,7,8,3),(3,8,9,4),(4,9,5,0)]])
        material = {"base_color":[0.68,0.78,0.9],"roughness":0.2,"metallic":0.88}
    elif mode == "tree":
        cylinder((0,0.9,0),0.18,1.8,10)
        sphere((0,2.0,0),(0.9,1.05,0.9),12,7)
        sphere((0.55,2.1,0.15),(0.62,0.72,0.62),10,6)
        sphere((-0.48,2.0,-0.12),(0.62,0.72,0.62),10,6)
        material = {"base_color":[0.16,0.42,0.2],"roughness":0.86,"metallic":0.0}
    elif mode == "crystal":
        cylinder((0,0.8,0),0.62,1.6,8,0.42)
        cylinder((0,1.95,0),0.42,0.7,8,0.0)
        material = {"base_color":[0.22,0.72,0.92],"roughness":0.16,"metallic":0.48}
    elif mode == "character":
        box((0,0.2,0),(0.9,1.1,0.48))
        sphere((0,1.05,0),(0.42,0.43,0.42),16,10)
        box((-0.62,0.25,0),(0.3,1.0,0.34))
        box((0.62,0.25,0),(0.3,1.0,0.34))
        box((-0.23,-0.72,0),(0.32,0.9,0.38))
        box((0.23,-0.72,0),(0.32,0.9,0.38))
        material = {"base_color":[0.52,0.58,0.68],"roughness":0.58,"metallic":0.12}
    else:
        segments = 8 if mode == "low_poly" else 24
        rings = 5 if mode == "low_poly" else 14
        sphere((0,0,0),(1.0,1.0,1.0),segments,rings)
        material = {"base_color":[0.48,0.56,0.68],"roughness":0.42,"metallic":0.18}
    return {"vertices":vertices,"faces":faces}, material

def create_mesh_asset(name, mesh=None, material=None, prompt="", preset=None):
    if mesh is None:
        mesh, generated_material = generate_polygon_mesh(prompt or name, preset)
        if material is None:
            material = generated_material
    vertices, faces = _validate_mesh(mesh)
    asset_id = secrets.token_hex(16)
    slug = _safe_name(name)
    material = material if isinstance(material, dict) else {}
    color = material.get("base_color", [0.72, 0.74, 0.78])
    if not isinstance(color, (list, tuple)) or len(color) != 3:
        raise ValueError("material.base_color must be an RGB array")
    color = [max(0.0, min(1.0, float(value))) for value in color]
    roughness = max(0.0, min(1.0, float(material.get("roughness", 0.55))))
    metallic = max(0.0, min(1.0, float(material.get("metallic", 0.0))))
    obj = ["mtllib " + slug + ".mtl", "o " + slug, "usemtl Surface"]
    obj.extend("v " + " ".join(f"{value:.6f}" for value in point) for point in vertices)
    obj.extend("f " + " ".join(str(index + 1) for index in face) for face in faces)
    mtl = [
        "newmtl Surface",
        "Ka 0.08 0.08 0.08",
        "Kd " + " ".join(f"{value:.6f}" for value in color),
        "Ks 0.35 0.35 0.35",
        f"Ns {max(1, int((1.0 - roughness) * 1000))}",
        f"d 1.0"
    ]
    metadata = {
        "name": slug,
        "format": "Wavefront OBJ",
        "geometry": "polygon_mesh",
        "vertex_count": len(vertices),
        "polygon_count": len(faces),
        "material": {"base_color": color, "roughness": roughness, "metallic": metallic},
        "blender_export": "not_attempted"
    }
    files = {
        slug + ".obj": "\n".join(obj) + "\n",
        slug + ".mtl": "\n".join(mtl) + "\n",
        "mesh.json": json.dumps({"vertices": vertices, "faces": faces, "material": metadata["material"]}, indent=2)
    }
    blender = os.getenv("LUQMIND_BLENDER_BIN") or shutil.which("blender")
    if blender:
        try:
            with tempfile.TemporaryDirectory(prefix="luqmind-blender-") as temp:
                temp_root = Path(temp)
                obj_path = temp_root / (slug + ".obj")
                obj_path.write_text(files[slug + ".obj"], encoding="utf-8")
                (temp_root / (slug + ".mtl")).write_text(files[slug + ".mtl"], encoding="utf-8")
                script = temp_root / "export.py"
                script.write_text(
                    "import bpy, sys\n"
                    "from pathlib import Path\n"
                    "args=sys.argv[sys.argv.index('--')+1:]\n"
                    "source=Path(args[0]); target=Path(args[1])\n"
                    "bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)\n"
                    "try: bpy.ops.wm.obj_import(filepath=str(source))\n"
                    "except Exception: bpy.ops.import_scene.obj(filepath=str(source))\n"
                    "for obj in bpy.context.scene.objects:\n"
                    " if obj.type=='MESH':\n"
                    "  bpy.context.view_layer.objects.active=obj; obj.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(island_margin=0.02); bpy.ops.object.mode_set(mode='OBJECT')\n"
                    "  mat=bpy.data.materials.new('LuqBot Imported Mesh PBR Surface'); mat.diffuse_color=(%.5f,%.5f,%.5f,1); mat.use_nodes=True\n"
                    "  bsdf=mat.node_tree.nodes.get('Principled BSDF'); bsdf.inputs['Base Color'].default_value=(%.5f,%.5f,%.5f,1); bsdf.inputs['Roughness'].default_value=%.5f; bsdf.inputs['Metallic'].default_value=%.5f\n"
                    
                    "  obj.data.materials.clear(); obj.data.materials.append(mat)\n"
                    "bpy.ops.wm.save_as_mainfile(filepath=str(target.with_suffix('.blend')))\n"
                    "bpy.ops.export_scene.gltf(filepath=str(target.with_suffix('.glb')), export_format='GLB')\n"
                    % (*color, *color, roughness, metallic),
                    encoding="utf-8"
                )
                target = temp_root / slug
                subprocess.run([blender, "--background", "--python", str(script), "--", str(obj_path), str(target)], check=True, timeout=180, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                for suffix in (".blend", ".glb"):
                    candidate = target.with_suffix(suffix)
                    if candidate.is_file():
                        files[slug + suffix] = candidate.read_bytes()
                if slug + ".glb" in files:
                    metadata["blender_export"] = "glb_and_blend"
        except Exception as exc:
            metadata["blender_export"] = "failed: " + type(exc).__name__
    asset_id = secrets.token_hex(16)
    archive = _save_zip(asset_id, files, metadata)
    return {
        "id": asset_id,
        "name": slug,
        "format": "obj+mtl" if metadata["blender_export"] != "glb_and_blend" else "obj+mtl+glb+blend",
        "vertex_count": len(vertices),
        "polygon_count": len(faces),
        "bytes": archive.stat().st_size,
        "blender_export": metadata["blender_export"],
        "download": "/v1/files/" + asset_id
    }

def create_roblox_scene(prompt, spec=None):
    if not isinstance(prompt, str) or not prompt.strip() or len(prompt) > 4000:
        raise ValueError("prompt must contain 1 to 4000 characters")
    if spec is not None:
        if not isinstance(spec, dict) or not isinstance(spec.get("parts"), list):
            raise ValueError("scene spec must contain a parts array")
        parts = spec["parts"]
    else:
        text = prompt.lower()
        parts = [{
            "name": "LuqMindGround",
            "shape": "Block",
            "size": [180, 2, 180],
            "position": [0, -1, 0],
            "color": [0.19, 0.23, 0.29],
            "material": "Slate",
            "anchored": True
        }]
        if any(word in text for word in ("obby", "parkour", "platform")):
            for index in range(12):
                parts.append({
                    "name": f"ParkourPlatform{index + 1}",
                    "shape": "Block",
                    "size": [10, 1.2, 10],
                    "position": [((index % 4) - 1.5) * 15, 3 + index * 2.2, (index // 4) * 19],
                    "color": [[0.15,0.75,0.95],[0.65,0.25,0.95],[0.15,0.9,0.55]][index % 3],
                    "material": "Neon" if index % 3 == 0 else "SmoothPlastic",
                    "anchored": True
                })
        elif any(word in text for word in ("house", "home", "building")):
            parts.extend([
                {"name":"HouseBody","shape":"Block","size":[28,18,24],"position":[0,9,0],"color":[0.78,0.68,0.51],"material":"Brick","anchored":True},
                {"name":"Roof","shape":"Wedge","size":[32,9,28],"position":[0,22,0],"color":[0.28,0.12,0.1],"material":"Slate","anchored":True},
                {"name":"FrontDoor","shape":"Block","size":[5,11,0.7],"position":[0,5.5,-12.4],"color":[0.22,0.11,0.06],"material":"Wood","anchored":True},
                {"name":"WindowLeft","shape":"Block","size":[5,5,0.5],"position":[-8,11,-12.5],"color":[0.2,0.7,0.95],"material":"Glass","anchored":True},
                {"name":"WindowRight","shape":"Block","size":[5,5,0.5],"position":[8,11,-12.5],"color":[0.2,0.7,0.95],"material":"Glass","anchored":True}
            ])
        elif any(word in text for word in ("city", "town", "skyline")):
            for index in range(14):
                height = 12 + (index * 17 % 45)
                parts.append({
                    "name":f"CityTower{index + 1}",
                    "shape":"Block",
                    "size":[12 + index % 3 * 3,height,12 + index % 4 * 2],
                    "position":[(index % 5 - 2) * 24,height / 2,(index // 5 - 1) * 26],
                    "color":[0.24 + (index % 3) * 0.12,0.31,0.43 + (index % 2) * 0.15],
                    "material":"Concrete",
                    "anchored":True
                })
        else:
            parts.extend([
                {"name":"HeroPlatform","shape":"Cylinder","size":[28,3,28],"position":[0,1,0],"color":[0.12,0.42,0.72],"material":"Metal","anchored":True},
                {"name":"FeaturePillar","shape":"Block","size":[5,22,5],"position":[0,13,0],"color":[0.15,0.78,0.9],"material":"Neon","anchored":True},
                {"name":"AccentOrb","shape":"Ball","size":[8,8,8],"position":[0,28,0],"color":[0.5,0.3,1.0],"material":"Neon","anchored":True}
            ])
    if not 1 <= len(parts) <= 300:
        raise ValueError("Roblox scene must contain between 1 and 300 parts")
    checked = []
    allowed_shapes = {"Block", "Ball", "Cylinder", "Wedge"}
    for index, part in enumerate(parts):
        if not isinstance(part, dict):
            raise ValueError("Each scene part must be an object")
        shape = str(part.get("shape", "Block"))
        if shape not in allowed_shapes:
            raise ValueError("Unsupported Roblox part shape: " + shape)
        def vector(key, default, low, high):
            value = part.get(key, default)
            if not isinstance(value, (list, tuple)) or len(value) != 3:
                raise ValueError(key + " must contain three numbers")
            result = [float(v) for v in value]
            if any(v < low or v > high for v in result):
                raise ValueError(key + " values are out of range")
            return result
        checked.append({
            "name": _safe_name(part.get("name", f"Part{index + 1}")),
            "shape": shape,
            "size": vector("size", [4, 1, 4], 0.2, 512),
            "position": vector("position", [0, 2, 0], -10000, 10000),
            "rotation": vector("rotation", [0, 0, 0], -360, 360),
            "color": vector("color", [0.7, 0.7, 0.7], 0, 1),
            "material": str(part.get("material", "SmoothPlastic"))[:40],
            "anchored": bool(part.get("anchored", True))
        })
    asset_id = secrets.token_hex(16)
    scene = {"name": _safe_name(prompt[:48]), "generator": "LuqMind Roblox Scene Builder", "parts": checked}
    encoded_scene = json.dumps(scene, ensure_ascii=False, indent=2)
    plugin_script = """local HttpService = game:GetService("HttpService")
local toolbar = plugin:CreateToolbar("LuqMind")
local button = toolbar:CreateButton("Insert generated scene", "Insert the LuqMind generated scene into Workspace", "")
local scene = HttpService:JSONDecode(""" + json.dumps(encoded_scene) + """)
button.Click:Connect(function()
    local folder = Instance.new("Folder")
    folder.Name = scene.name or "LuqMindGenerated"
    folder.Parent = workspace
    for _, spec in ipairs(scene.parts) do
        local part = Instance.new("Part")
        part.Name = spec.name
        local shapes = {Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Wedge = Enum.PartType.Wedge}
        part.Shape = shapes[spec.shape] or Enum.PartType.Block
        part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
        part.Position = Vector3.new(spec.position[1], spec.position[2], spec.position[3])
        part.Orientation = Vector3.new(spec.rotation[1], spec.rotation[2], spec.rotation[3])
        part.Color = Color3.new(spec.color[1], spec.color[2], spec.color[3])
        local material = Enum.Material:FindFirstChild(spec.material)
        part.Material = material or Enum.Material.SmoothPlastic
        part.Anchored = spec.anchored
        part.Parent = folder
    end
    print("LuqMind inserted " .. tostring(#scene.parts) .. " parts")
end)
"""
    archive = _save_zip(asset_id, {
        "scene.json": encoded_scene,
        "LuqMindRobloxImporter.lua": plugin_script
    }, {"format": "roblox-studio-plugin-bundle", "parts": len(checked)})
    return {"id": asset_id, "scene": scene, "part_count": len(checked), "plugin_file": "LuqMindRobloxImporter.lua", "download": "/v1/files/" + asset_id, "bytes": archive.stat().st_size}

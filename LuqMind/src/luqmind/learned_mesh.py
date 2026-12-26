import hashlib
import json
import os
from pathlib import Path

def _mesh_model_class(torch, nn):
    class MeshTransformer(nn.Module):
        def __init__(self, config):
            super().__init__()
            d = config["n_embd"]
            self.token = nn.Embedding(256, d)
            self.position = nn.Embedding(config["block_size"], d)
            layer = nn.TransformerEncoderLayer(d_model=d, nhead=config["n_head"], dim_feedforward=d*4, dropout=0.0, activation="gelu", batch_first=True, norm_first=True)
            self.layers = nn.TransformerEncoder(layer, num_layers=config["n_layer"])
            self.norm = nn.LayerNorm(d)
            self.output = nn.Linear(d, 256, bias=False)
            self.output.weight = self.token.weight

        def forward(self, tokens):
            length = tokens.size(1)
            pos = torch.arange(length, device=tokens.device).unsqueeze(0)
            hidden = self.token(tokens) + self.position(pos)
            mask = torch.triu(torch.ones(length, length, device=tokens.device, dtype=torch.bool), diagonal=1)
            return self.output(self.norm(self.layers(hidden, mask=mask)))
    return MeshTransformer

def generate_learned_mesh(prompt, output_dir="artifacts/learned-3d"):
    root = Path(os.getenv("LUQBOT_MESH_MODEL_PATH", "artifacts/luqbot-mesh"))
    if not (root / "model.json").is_file() or not (root / "mesh_model.pt").is_file():
        raise RuntimeError("LuqBot mesh checkpoint is missing. Procedural geometry is disabled; train and install a reviewed learned mesh checkpoint before requesting generated 3D assets.")
    try:
        import torch
        from torch import nn
    except ImportError as exc:
        raise RuntimeError("The learned mesh generator requires the PyTorch inference dependency and a trained checkpoint.") from exc
    metadata = json.loads((root / "model.json").read_text(encoding="utf-8"))
    config = metadata["config"]
    model_class = _mesh_model_class(torch, nn)
    model = model_class(config)
    model.load_state_dict(torch.load(root / "mesh_model.pt", map_location="cpu", weights_only=True))
    model.eval()
    prefix = ("# LuqBot prompt: " + str(prompt)[:500] + "\n").encode("utf-8")
    seed = int.from_bytes(hashlib.sha256(str(prompt).encode()).digest()[:8], "big") % (2**31)
    generator = torch.Generator().manual_seed(seed)
    tokens = torch.tensor([list(prefix[-config["block_size"]+1:])], dtype=torch.long)
    with torch.inference_mode():
        for _ in range(config["block_size"]):
            context = tokens[:, -config["block_size"]:]
            logits = model(context)[:, -1, :] / 0.85
            values, indices = torch.topk(logits, k=32, dim=-1)
            probs = torch.softmax(values, dim=-1)
            selected = indices.gather(-1, torch.multinomial(probs, 1, generator=generator))
            tokens = torch.cat([tokens, selected], dim=1)
            if int(selected.item()) == 10 and tokens.size(1) > len(prefix) + 256:
                break
    decoded = bytes(tokens[0].tolist()).decode("utf-8", "ignore")
    vertices = []
    faces = []
    for line in decoded.splitlines():
        parts = line.split()
        if len(parts) == 4 and parts[0] == "v":
            try:
                point = [float(value) for value in parts[1:]]
                if all(abs(value) < 10000 for value in point):
                    vertices.append(point)
            except ValueError:
                pass
        elif len(parts) >= 4 and parts[0] == "f":
            try:
                face = [int(value.split("/")[0])-1 for value in parts[1:]]
                if all(0 <= value < len(vertices) for value in face):
                    faces.append(face)
            except ValueError:
                pass
    if len(vertices) < 3 or not faces:
        raise RuntimeError("The learned mesh model did not produce valid polygon geometry. No procedural substitute will be generated.")
    slug = "luqbot-" + hashlib.sha256((str(prompt) + str(seed)).encode()).hexdigest()[:12]
    target = Path(output_dir)
    target.mkdir(parents=True, exist_ok=True)
    path = target / (slug + ".obj")
    lines = ["# LuqBot learned polygon mesh", *("v %.6f %.6f %.6f" % tuple(vertex) for vertex in vertices), *("f " + " ".join(str(index+1) for index in face) for face in faces)]
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return {"model": metadata["name"], "training_steps": metadata["training_steps"], "training_assets": metadata["dataset_files"], "vertex_count": len(vertices), "polygon_count": len(faces), "format": "OBJ polygon mesh", "photorealistic_guaranteed": False, "note": "Learned polygon geometry generated from the supplied OBJ corpus. Add UVs, PBR maps and licensed high-detail training assets for photorealistic results.", "filename": path.name, "vertices": vertices, "faces": faces, "obj": path.read_text(encoding="utf-8")}

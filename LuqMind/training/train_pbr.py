import argparse
import json
from pathlib import Path

import torch
from torch import nn

GEOMETRY = ("v ", "vt ", "vn ", "f ", "mtllib ", "usemtl ")
MATERIAL = ("newmtl ", "Kd ", "Ks ", "Ns ", "d ", "Tr ", "Pr ", "Pm ", "Ps ", "Ke ", "map_Kd ", "map_Ks ", "map_Ns ", "map_d ", "map_Bump ", "bump ", "norm ", "disp ", "decal ")

class AssetTransformer(nn.Module):
    def __init__(self, config):
        super().__init__()
        width = config["width"]
        self.token = nn.Embedding(256, width)
        self.position = nn.Embedding(config["block_size"], width)
        layer = nn.TransformerEncoderLayer(d_model=width, nhead=config["heads"], dim_feedforward=width * 4, dropout=0.0, activation="gelu", batch_first=True, norm_first=True)
        self.layers = nn.TransformerEncoder(layer, num_layers=config["layers"])
        self.norm = nn.LayerNorm(width)
        self.output = nn.Linear(width, 256, bias=False)
        self.output.weight = self.token.weight

    def forward(self, tokens):
        positions = torch.arange(tokens.size(1), device=tokens.device).unsqueeze(0)
        hidden = self.token(tokens) + self.position(positions)
        mask = torch.triu(torch.ones(tokens.size(1), tokens.size(1), device=tokens.device, dtype=torch.bool), diagonal=1)
        return self.output(self.norm(self.layers(hidden, mask=mask)))

def read_assets(root):
    root = Path(root)
    assets = []
    report = []
    for obj in sorted(root.rglob("*.obj")):
        try:
            lines = obj.read_text(encoding="utf-8", errors="ignore").splitlines()
            kept = [line.strip() for line in lines if line.startswith(GEOMETRY)]
            counts = {key: sum(line.startswith(key + " ") for line in lines) for key in ("v", "vt", "vn", "f", "usemtl")}
            mtls = [line.split(maxsplit=1)[1] for line in lines if line.startswith("mtllib ") and len(line.split(maxsplit=1)) == 2]
            material_lines = []
            textures = []
            for name in mtls:
                mtl = (obj.parent / name).resolve()
                if obj.parent.resolve() not in mtl.parents or not mtl.is_file():
                    continue
                mtl_lines = mtl.read_text(encoding="utf-8", errors="ignore").splitlines()
                material_lines.extend(line.strip() for line in mtl_lines if line.startswith(MATERIAL))
                for line in mtl_lines:
                    if line.startswith(("map_Kd ", "map_Bump ", "bump ", "norm ", "disp ", "map_Ks ", "map_Ns ")):
                        texture = (mtl.parent / line.split()[-1]).resolve()
                        if mtl.parent.resolve() in texture.parents and texture.is_file():
                            textures.append(texture)
            if counts["v"] < 16 or counts["f"] < 8:
                report.append({"asset": str(obj), "accepted": False, "reason": "Needs 16 vertices and 8 faces"})
                continue
            if not counts["vt"] or not counts["vn"] or not material_lines or not textures:
                report.append({"asset": str(obj), "accepted": False, "reason": "Needs UVs, normals, MTL materials and referenced texture images"})
                continue
            features = {
                "asset": obj.stem,
                "vertices": counts["v"],
                "uv_coordinates": counts["vt"],
                "normals": counts["vn"],
                "faces": counts["f"],
                "albedo_map": any(x.startswith("map_Kd ") for x in material_lines),
                "roughness": any(x.startswith("Pr ") for x in material_lines),
                "metallic": any(x.startswith("Pm ") for x in material_lines),
                "normal_map": any(x.startswith(("map_Bump ", "bump ", "norm ")) for x in material_lines),
                "texture_count": len(textures)
            }
            header = "# LUQBOT_PBR_ASSET " + json.dumps(features, sort_keys=True)
            assets.append((obj, (header + "\n" + "\n".join(kept + material_lines) + "\n").encode("utf-8")))
            report.append({"asset": str(obj), "accepted": True, **features})
        except (OSError, UnicodeError, ValueError) as exc:
            report.append({"asset": str(obj), "accepted": False, "reason": str(exc)})
    return assets, report

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--data", default="LuqMind/training/mesh_dataset")
    parser.add_argument("--output", default="artifacts/luqbot-pbr")
    parser.add_argument("--steps", type=int, default=4000)
    parser.add_argument("--block-size", type=int, default=1024)
    parser.add_argument("--min-assets", type=int, default=16)
    args = parser.parse_args()
    assets, report = read_assets(args.data)
    accepted = [item for item in assets if len(item[1]) > args.block_size]
    if len(accepted) < args.min_assets:
        raise SystemExit("PBR training stopped: need at least " + str(args.min_assets) + " complete licensed OBJ+MTL+UV+normal+texture assets. Accepted: " + str(len(accepted)) + ".")
    stream = b"\n".join(item[1] for item in accepted)
    config = {"block_size": args.block_size, "width": 128, "heads": 4, "layers": 4}
    device = "cuda" if torch.cuda.is_available() else "cpu"
    torch.manual_seed(20261226)
    model = AssetTransformer(config).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=1.5e-4)
    data = torch.tensor(list(stream), dtype=torch.long, device=device)
    history = []
    model.train()
    for step in range(args.steps):
        starts = torch.randint(0, len(data) - args.block_size - 1, (4,), device=device)
        x = torch.stack([data[i:i + args.block_size] for i in starts])
        y = torch.stack([data[i + 1:i + args.block_size + 1] for i in starts])
        loss = nn.functional.cross_entropy(model(x).reshape(-1, 256), y.reshape(-1))
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        if (step + 1) % 100 == 0:
            history.append({"step": step + 1, "loss": round(float(loss.detach()), 6)})
            print("step", step + 1, "loss", history[-1]["loss"], flush=True)
    output = Path(args.output)
    output.mkdir(parents=True, exist_ok=True)
    torch.save(model.cpu().state_dict(), output / "pbr_model.pt")
    manifest = {
        "name": "LuqBot PBR Asset Transformer",
        "architecture": "causal byte-level Transformer over validated OBJ topology, UV, normal and MTL material records",
        "config": config,
        "training_steps": args.steps,
        "training_bytes": len(stream),
        "training_assets": len(accepted),
        "loss_history": history,
        "dataset_report": report,
        "limitations": "Texture image files are validated and counted but their pixels are not encoded. This learns geometry and material-reference syntax, not photorealistic texture synthesis or semantic text-to-3D alignment."
    }
    (output / "model.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (output / "dataset_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(manifest, indent=2))

if __name__ == "__main__":
    main()

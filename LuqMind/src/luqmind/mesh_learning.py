import argparse
import json
import math
import random
from pathlib import Path

def read_obj_points(path):
    points = []
    for line_number, line in enumerate(Path(path).read_text(encoding="utf-8", errors="strict").splitlines(), 1):
        parts = line.strip().split()
        if not parts or parts[0] != "v":
            continue
        if len(parts) < 4:
            raise ValueError(f"{path}:{line_number}: malformed vertex")
        point = tuple(float(value) for value in parts[1:4])
        if not all(math.isfinite(value) for value in point):
            raise ValueError(f"{path}:{line_number}: non-finite vertex")
        points.append(point)
    if len(points) < 3:
        raise ValueError(f"{path}: at least three mesh vertices are required")
    center = tuple(sum(point[i] for point in points) / len(points) for i in range(3))
    centered = [tuple(point[i] - center[i] for i in range(3)) for point in points]
    scale = max(math.sqrt(sum(value * value for value in point)) for point in centered) or 1.0
    return [tuple(value / scale for value in point) for point in centered]

def load_mesh_dataset(data_dir, points_per_mesh=128):
    files = sorted(Path(data_dir).rglob("*.obj"))
    if not files:
        raise SystemExit("No OBJ training meshes found. Add licensed OBJ files under data/meshes; Wikipedia articles are not geometry datasets.")
    clouds = []
    for path in files:
        points = read_obj_points(path)
        if len(points) >= points_per_mesh:
            selected = random.sample(points, points_per_mesh)
        else:
            selected = list(points)
            selected.extend(random.choice(points) for _ in range(points_per_mesh - len(selected)))
        clouds.append(selected)
    return clouds, files

def build_model(torch, latent_dim, points_per_mesh):
    from torch import nn

    class PointCloudAutoencoder(nn.Module):
        def __init__(self):
            super().__init__()
            self.encoder = nn.Sequential(
                nn.Linear(3, 64), nn.GELU(),
                nn.Linear(64, 128), nn.GELU(),
                nn.Linear(128, latent_dim)
            )
            self.decoder = nn.Sequential(
                nn.Linear(latent_dim, 256), nn.GELU(),
                nn.Linear(256, 512), nn.GELU(),
                nn.Linear(512, points_per_mesh * 3)
            )

        def forward(self, points):
            features = self.encoder(points)
            latent = features.max(dim=1).values
            return self.decoder(latent).view(-1, points_per_mesh, 3)

    return PointCloudAutoencoder()

def train(data_dir, output_dir, steps=500, points_per_mesh=128, latent_dim=128, learning_rate=0.0003):
    try:
        import torch
    except ImportError as exc:
        raise RuntimeError("Install the training extra: pip install '.[train]'") from exc
    if steps < 1 or points_per_mesh < 8 or latent_dim < 8:
        raise ValueError("Invalid mesh training dimensions.")
    clouds, files = load_mesh_dataset(data_dir, points_per_mesh)
    dataset = torch.tensor(clouds, dtype=torch.float32)
    device = "cuda" if torch.cuda.is_available() else "cpu"
    model = build_model(torch, latent_dim, points_per_mesh).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=learning_rate)
    model.train()
    losses = []
    for step in range(steps):
        batch = dataset[torch.randint(0, len(dataset), (min(8, len(dataset)),))].to(device)
        reconstructed = model(batch)
        distances = torch.cdist(reconstructed, batch)
        loss = distances.min(dim=2).values.mean() + distances.min(dim=1).values.mean()
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        losses.append(float(loss.detach().cpu()))
    output = Path(output_dir)
    output.mkdir(parents=True, exist_ok=True)
    torch.save(model.cpu().state_dict(), output / "mesh_point_autoencoder.pt")
    metadata = {
        "name": "LuqMind experimental point-cloud geometry encoder",
        "architecture": "PointNet-style max-pooled point-cloud autoencoder",
        "training_objective": "symmetric Chamfer reconstruction loss",
        "mesh_files": len(files),
        "points_per_mesh": points_per_mesh,
        "latent_dimension": latent_dim,
        "training_steps": steps,
        "final_loss": losses[-1],
        "device": device,
        "learns": ["normalized 3D point distributions"],
        "does_not_learn_yet": ["mesh face topology", "UV coordinates", "PBR materials", "textures", "photorealistic rendering"],
        "warning": "Experimental geometry representation only; this checkpoint is not a validated mesh generator."
    }
    (output / "mesh_model.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(metadata), flush=True)
    return metadata

def main():
    parser = argparse.ArgumentParser(description="Train LuqMind's experimental point-cloud geometry encoder from licensed OBJ meshes.")
    parser.add_argument("--data-dir", default="data/meshes")
    parser.add_argument("--output-dir", default="artifacts/mesh-model")
    parser.add_argument("--steps", type=int, default=500)
    parser.add_argument("--points-per-mesh", type=int, default=128)
    parser.add_argument("--latent-dim", type=int, default=128)
    args = parser.parse_args()
    train(args.data_dir, args.output_dir, args.steps, args.points_per_mesh, args.latent_dim)

if __name__ == "__main__":
    main()

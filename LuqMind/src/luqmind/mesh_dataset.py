import argparse
import json
import random
from pathlib import Path

PERMITTED_LICENSES = {"cc0", "by", "by-sa"}

def download_objaverse_meshes(output_dir, limit=24, candidate_pool=10000, seed=2026):
    try:
        import objaverse
        import trimesh
    except ImportError as exc:
        raise RuntimeError("Install the mesh extra: pip install '.[mesh]'") from exc
    if limit < 1 or candidate_pool < limit:
        raise ValueError("candidate-pool must be at least limit and both must be positive")
    root = Path(output_dir)
    root.mkdir(parents=True, exist_ok=True)
    uids = objaverse.load_uids()
    candidates = random.Random(seed).sample(uids, min(len(uids), candidate_pool))
    annotations = objaverse.load_annotations(candidates)
    selected = []
    for uid in candidates:
        item = annotations.get(uid, {})
        license_code = str(item.get("license", "")).lower()
        if item.get("isDownloadable") and license_code in PERMITTED_LICENSES:
            selected.append((uid, item))
        if len(selected) >= limit:
            break
    if not selected:
        raise RuntimeError("No downloadable Objaverse assets with CC0, CC-BY or CC-BY-SA licenses were found.")
    downloaded = objaverse.load_objects(uids=[uid for uid, _ in selected], download_processes=2)
    manifest = []
    for uid, annotation in selected:
        source = downloaded.get(uid)
        if not source:
            continue
        try:
            loaded = trimesh.load(source, force="scene")
            mesh = loaded.dump(concatenate=True) if isinstance(loaded, trimesh.Scene) else loaded
            if mesh is None or len(getattr(mesh, "vertices", [])) < 3:
                continue
            target = root / f"{uid}.obj"
            mesh.export(target, file_type="obj")
            manifest.append({
                "uid": uid,
                "name": annotation.get("name", uid),
                "license": annotation.get("license"),
                "source_url": annotation.get("viewerUrl"),
                "obj_file": target.name
            })
        except Exception as exc:
            print(json.dumps({"uid": uid, "warning": str(exc)[:200]}), flush=True)
    if not manifest:
        raise RuntimeError("Downloaded Objaverse assets could not be converted to usable OBJ meshes.")
    (root / "objaverse-attribution.json").write_text(json.dumps({
        "dataset": "Objaverse 1.0",
        "dataset_url": "https://objaverse.allenai.org/",
        "dataset_citation": "Deitke et al., Objaverse: A Universe of Annotated 3D Objects, CVPR 2023.",
        "license_policy": "Only per-object CC0, CC-BY and CC-BY-SA assets were selected. Retain this manifest and comply with each asset license.",
        "assets": manifest
    }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    result = {"downloaded_and_converted": len(manifest), "requested": limit, "output_dir": str(root)}
    print(json.dumps(result), flush=True)
    return result

def main():
    parser = argparse.ArgumentParser(description="Download license-filtered Objaverse assets and convert GLB meshes to OBJ.")
    parser.add_argument("--output-dir", default="data/meshes")
    parser.add_argument("--limit", type=int, default=24)
    parser.add_argument("--candidate-pool", type=int, default=10000)
    args = parser.parse_args()
    download_objaverse_meshes(args.output_dir, args.limit, args.candidate_pool)

if __name__ == "__main__":
    main()

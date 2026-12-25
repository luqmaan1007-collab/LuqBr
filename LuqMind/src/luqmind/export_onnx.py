import argparse
import json
from pathlib import Path

import torch

from .train import build_model


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model-dir", default="artifacts/luqmind")
    parser.add_argument("--output", default="artifacts/luqmind/luqmind.onnx")
    args = parser.parse_args()
    root = Path(args.model_dir)
    metadata = json.loads((root / "model.json").read_text(encoding="utf-8"))
    model = build_model(metadata["config"])
    state = torch.load(root / "model.pt", map_location="cpu", weights_only=True)
    model.load_state_dict(state)
    model.eval()
    destination = Path(args.output)
    destination.parent.mkdir(parents=True, exist_ok=True)
    example = torch.ones((1, min(32, int(metadata["config"]["block_size"]))), dtype=torch.long)
    torch.onnx.export(
        model,
        (example,),
        str(destination),
        input_names=["input_ids"],
        output_names=["logits"],
        dynamic_axes={"input_ids": {0: "batch", 1: "sequence"}, "logits": {0: "batch", 1: "sequence"}},
        opset_version=17,
        do_constant_folding=True,
        dynamo=False
    )
    report = {
        "format": "ONNX",
        "opset": 17,
        "file": str(destination),
        "bytes": destination.stat().st_size,
        "parameter_count": metadata["parameter_count"],
        "training_tokens_processed": metadata["training_tokens_processed"],
        "source_checkpoint": str(root / "model.pt")
    }
    destination.with_suffix(".onnx.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report), flush=True)


if __name__ == "__main__":
    main()

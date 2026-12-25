import argparse
import json
from pathlib import Path

import torch

from .train import build_model

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model-dir", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    root = Path(args.model_dir)
    metadata = json.loads((root / "model.json").read_text(encoding="utf-8"))
    model = build_model(metadata["config"])
    state = torch.load(root / "model.pt", map_location="cpu", weights_only=True)
    model.load_state_dict(state)
    model.eval()
    example = torch.zeros((1, min(16, int(metadata["config"]["block_size"]))), dtype=torch.long)
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    torch.onnx.export(
        model,
        example,
        str(output),
        input_names=["input_ids"],
        output_names=["logits"],
        dynamic_axes={"input_ids": {0: "batch", 1: "sequence"}, "logits": {0: "batch", 1: "sequence"}},
        opset_version=17,
        dynamo=False
    )
    report = {
        "format": "ONNX",
        "opset": 17,
        "parameter_count": metadata["parameter_count"],
        "vocab_size": metadata["config"]["vocab_size"],
        "source_checkpoint": "model.pt"
    }
    output.with_suffix(".json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report), flush=True)

if __name__ == "__main__":
    main()

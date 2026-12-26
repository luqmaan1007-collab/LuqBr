import argparse
import json
import random
import time
from pathlib import Path

import torch
from torch import nn

from .train import build_model, read_corpus

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-dir", default="artifacts/luqmind")
    parser.add_argument("--data-dir", required=True)
    parser.add_argument("--output-dir", default="artifacts/luqmind-finetuned")
    parser.add_argument("--steps", type=int, default=500)
    parser.add_argument("--batch-size", type=int, default=8)
    parser.add_argument("--learning-rate", type=float, default=0.00003)
    parser.add_argument("--holdout", type=float, default=0.1)
    args = parser.parse_args()
    if args.steps < 1 or args.batch_size < 1 or args.learning_rate <= 0 or not 0 <= args.holdout < 0.5:
        raise SystemExit("Invalid fine-tuning settings.")
    base = Path(args.base_dir)
    metadata = json.loads((base / "model.json").read_text(encoding="utf-8"))
    data, files, byte_count, categories = read_corpus(args.data_dir)
    block = int(metadata["config"]["block_size"])
    minimum_partition = block + 2
    if len(data) < minimum_partition * 2:
        raise SystemExit("Fine-tuning corpus must contain at least two model-context windows for training and validation.")
    split = int(len(data) * (1 - args.holdout))
    split = min(max(split, minimum_partition), len(data) - minimum_partition)
    train_data, valid_data = data[:split], data[split:]
    random.seed(20261226)
    torch.manual_seed(20261226)
    device = "cuda" if torch.cuda.is_available() else "cpu"
    model = build_model(metadata["config"]).to(device)
    state = torch.load(base / "model.pt", map_location=device, weights_only=True)
    model.load_state_dict(state)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.learning_rate)
    output = Path(args.output_dir)
    output.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    def loss_on(source):
        model.eval()
        with torch.no_grad():
            offsets = torch.randint(0, len(source) - block - 1, (min(8, args.batch_size),))
            batch = torch.stack([source[int(offset):int(offset) + block + 1] for offset in offsets]).to(device)
            logits = model(batch[:, :-1])
            return float(nn.functional.cross_entropy(logits.reshape(-1, logits.size(-1)), batch[:, 1:].reshape(-1)).item())
    initial_validation_loss = loss_on(valid_data)
    model.train()
    final_loss = None
    for step in range(1, args.steps + 1):
        offsets = torch.randint(0, len(train_data) - block - 1, (args.batch_size,))
        batch = torch.stack([train_data[int(offset):int(offset) + block + 1] for offset in offsets]).to(device)
        logits = model(batch[:, :-1])
        loss = nn.functional.cross_entropy(logits.reshape(-1, logits.size(-1)), batch[:, 1:].reshape(-1))
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        final_loss = float(loss.item())
        if step % 100 == 0:
            print(json.dumps({"step": step, "training_loss": round(final_loss, 5)}), flush=True)
    validation_loss = loss_on(valid_data)
    torch.save(model.state_dict(), output / "model.pt")
    result = dict(metadata)
    result.update({"name": "LuqMind fine-tuned checkpoint", "fine_tuned_from": str(base.resolve()), "fine_tuning_method": "full_parameter_supervised_fine_tuning", "fine_tuning_steps": args.steps, "fine_tuning_files": files, "fine_tuning_bytes": byte_count, "fine_tuning_categories": categories, "initial_validation_loss": initial_validation_loss, "final_validation_loss": validation_loss, "final_training_loss": final_loss, "fine_tuning_seconds": round(time.monotonic() - started, 2), "device": device})
    (output / "model.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result), flush=True)

if __name__ == "__main__":
    main()

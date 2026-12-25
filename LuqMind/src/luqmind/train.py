import argparse
import json
import math
import random
import time
from pathlib import Path

import torch
from torch import nn

def read_corpus(data_dir):
    root = Path(data_dir)
    encoded = []
    files = 0
    unique_bytes = 0
    for path in sorted(root.rglob("*")):
        if not path.is_file():
            continue
        if path.suffix.lower() == ".txt":
            content = path.read_text(encoding="utf-8", errors="replace").strip()
            if content:
                raw = content.encode("utf-8")
                encoded.extend(raw)
                encoded.append(256)
                unique_bytes += len(raw)
                files += 1
        elif path.suffix.lower() == ".jsonl":
            for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if not line.strip():
                    continue
                try:
                    record = json.loads(line)
                except json.JSONDecodeError as exc:
                    raise SystemExit(f"Invalid JSONL at {path}:{line_number}: {exc}") from exc
                messages = record.get("messages") if isinstance(record, dict) else None
                if not isinstance(messages, list) or not messages:
                    raise SystemExit(f"Expected a non-empty messages array at {path}:{line_number}")
                parts = []
                for message in messages:
                    if not isinstance(message, dict) or message.get("role") not in {"system", "user", "assistant"} or not isinstance(message.get("content"), str):
                        raise SystemExit(f"Invalid chat message at {path}:{line_number}")
                    parts.append(message["role"].capitalize() + ": " + message["content"].strip())
                raw = ("\n".join(parts) + "\n").encode("utf-8")
                encoded.extend(raw)
                encoded.append(256)
                unique_bytes += len(raw)
                files += 1
    if unique_bytes < 1024:
        raise SystemExit(f"Training corpus must contain at least 1,024 UTF-8 bytes; found {unique_bytes}")
    return torch.tensor(encoded, dtype=torch.long), files

def build_model(config):
    class GPT(nn.Module):
        def __init__(self):
            super().__init__()
            d = config["n_embd"]
            self.token = nn.Embedding(257, d)
            self.position = nn.Embedding(config["block_size"], d)
            layer = nn.TransformerEncoderLayer(
                d_model=d,
                nhead=config["n_head"],
                dim_feedforward=d * 4,
                dropout=0.05,
                activation="gelu",
                batch_first=True,
                norm_first=True
            )
            self.layers = nn.TransformerEncoder(layer, num_layers=config["n_layer"])
            self.norm = nn.LayerNorm(d)
            self.output = nn.Linear(d, 257, bias=False)
            self.output.weight = self.token.weight

        def forward(self, tokens):
            length = tokens.size(1)
            positions = torch.arange(length, device=tokens.device).unsqueeze(0)
            hidden = self.token(tokens) + self.position(positions)
            mask = torch.triu(torch.ones(length, length, device=tokens.device, dtype=torch.bool), diagonal=1)
            return self.output(self.norm(self.layers(hidden, mask=mask)))

    return GPT()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--data-dir", default="data")
    parser.add_argument("--output-dir", default="artifacts/luqmind")
    parser.add_argument("--minutes", type=float, default=10)
    parser.add_argument("--steps", type=int, default=0)
    parser.add_argument("--block-size", type=int, default=128)
    parser.add_argument("--layers", type=int, default=2)
    parser.add_argument("--heads", type=int, default=4)
    parser.add_argument("--width", type=int, default=128)
    parser.add_argument("--batch-size", type=int, default=16)
    parser.add_argument("--learning-rate", type=float, default=0.0003)
    args = parser.parse_args()
    if args.width % args.heads or args.block_size < 16 or args.minutes < 0:
        raise SystemExit("Invalid model dimensions or training duration")
    torch.manual_seed(20261225)
    random.seed(20261225)
    data, file_count = read_corpus(args.data_dir)
    config = {
        "vocab_size": 257,
        "block_size": args.block_size,
        "n_layer": args.layers,
        "n_head": args.heads,
        "n_embd": args.width
    }
    device = "cuda" if torch.cuda.is_available() else "cpu"
    model = build_model(config).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.learning_rate)
    parameter_count = sum(parameter.numel() for parameter in model.parameters())
    output = Path(args.output_dir)
    output.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    deadline = started + args.minutes * 60
    step = 0
    model.train()
    while (step < args.steps if args.steps else time.monotonic() < deadline):
        offsets = torch.randint(0, len(data) - args.block_size - 1, (args.batch_size,))
        batch = torch.stack([data[int(offset):int(offset) + args.block_size + 1] for offset in offsets]).to(device)
        inputs, targets = batch[:, :-1], batch[:, 1:]
        logits = model(inputs)
        loss = nn.functional.cross_entropy(logits.reshape(-1, 257), targets.reshape(-1))
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        step += 1
        if step % 100 == 0:
            print(json.dumps({"step": step, "loss": round(float(loss.item()), 5), "elapsed_seconds": round(time.monotonic() - started, 1)}), flush=True)
        if args.steps and step >= args.steps:
            break
    model.eval()
    torch.save(model.state_dict(), output / "model.pt")
    metadata = {
        "name": "LuqMind Local Prototype",
        "architecture": "byte-level causal transformer",
        "config": config,
        "parameter_count": parameter_count,
        "training_steps": step,
        "batch_size": args.batch_size,
        "training_tokens_processed": step * args.batch_size * args.block_size,
        "training_bytes": int(len(data)),
        "training_files": file_count,
        "training_seconds": round(time.monotonic() - started, 2),
        "device": device,
        "external_model_provider": False
    }
    (output / "model.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(metadata), flush=True)

if __name__ == "__main__":
    main()

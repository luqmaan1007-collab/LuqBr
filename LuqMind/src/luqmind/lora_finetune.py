import argparse
import json
import random
import time
from pathlib import Path

import torch
from torch import nn
from torch.nn import functional as F

from .train import build_model, read_corpus


class LoRALinear(nn.Module):
    def __init__(self, base, rank=8, alpha=16, dropout=0.05):
        super().__init__()
        self.base = base
        self.rank = rank
        self.scale = alpha / rank
        for parameter in self.base.parameters():
            parameter.requires_grad_(False)
        self.dropout = nn.Dropout(dropout)
        self.lora_a = nn.Parameter(torch.empty(rank, base.in_features))
        self.lora_b = nn.Parameter(torch.zeros(base.out_features, rank))
        nn.init.kaiming_uniform_(self.lora_a, a=5 ** 0.5)

    def forward(self, value):
        update = F.linear(F.linear(self.dropout(value), self.lora_a), self.lora_b)
        return self.base(value) + update * self.scale

    def merge(self):
        with torch.no_grad():
            self.base.weight.add_(self.lora_b @ self.lora_a, alpha=self.scale)
        return self.base


def inject_lora(module, rank, alpha):
    for name, child in list(module.named_children()):
        if isinstance(child, nn.Linear):
            setattr(module, name, LoRALinear(child, rank, alpha))
        else:
            inject_lora(child, rank, alpha)


def merge_lora(module):
    for name, child in list(module.named_children()):
        if isinstance(child, LoRALinear):
            setattr(module, name, child.merge())
        else:
            merge_lora(child)


def main():
    parser = argparse.ArgumentParser(description="LoRA fine-tuning for a saved LuqMind checkpoint")
    parser.add_argument("--base-dir", default="artifacts/luqmind")
    parser.add_argument("--data-dir", required=True)
    parser.add_argument("--output-dir", default="artifacts/luqmind-lora")
    parser.add_argument("--steps", type=int, default=500)
    parser.add_argument("--batch-size", type=int, default=8)
    parser.add_argument("--rank", type=int, default=8)
    parser.add_argument("--alpha", type=int, default=16)
    parser.add_argument("--learning-rate", type=float, default=0.0001)
    args = parser.parse_args()
    if min(args.steps, args.batch_size, args.rank, args.alpha) < 1 or args.learning_rate <= 0:
        raise SystemExit("Training steps, batch size, LoRA rank, alpha, and learning rate must be positive.")
    base = Path(args.base_dir)
    metadata = json.loads((base / "model.json").read_text(encoding="utf-8"))
    data, files, byte_count, categories = read_corpus(args.data_dir)
    block = int(metadata["config"]["block_size"])
    if len(data) < (block + 2) * 2:
        raise SystemExit("LoRA corpus needs at least two context windows for training.")
    split = min(max(int(len(data) * 0.9), block + 2), len(data) - block - 2)
    train_data, valid_data = data[:split], data[split:]
    random.seed(20261228)
    torch.manual_seed(20261228)
    device = "cuda" if torch.cuda.is_available() else "cpu"
    model = build_model(metadata["config"]).to(device)
    model.load_state_dict(torch.load(base / "model.pt", map_location=device, weights_only=True))
    inject_lora(model, args.rank, args.alpha)
    trainable = [parameter for parameter in model.parameters() if parameter.requires_grad]
    optimizer = torch.optim.AdamW(trainable, lr=args.learning_rate)
    def loss_on(source):
        model.eval()
        with torch.no_grad():
            offsets = torch.randint(0, len(source) - block - 1, (min(8, args.batch_size),))
            batch = torch.stack([source[int(offset):int(offset) + block + 1] for offset in offsets]).to(device)
            logits = model(batch[:, :-1])
            return float(F.cross_entropy(logits.reshape(-1, logits.size(-1)), batch[:, 1:].reshape(-1)).item())
    initial_loss = loss_on(valid_data)
    model.train()
    started = time.monotonic()
    final_loss = None
    for step in range(1, args.steps + 1):
        offsets = torch.randint(0, len(train_data) - block - 1, (args.batch_size,))
        batch = torch.stack([train_data[int(offset):int(offset) + block + 1] for offset in offsets]).to(device)
        logits = model(batch[:, :-1])
        loss = F.cross_entropy(logits.reshape(-1, logits.size(-1)), batch[:, 1:].reshape(-1))
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(trainable, 1.0)
        optimizer.step()
        final_loss = float(loss.item())
        if step % 100 == 0:
            print(json.dumps({"step": step, "training_loss": round(final_loss, 5)}), flush=True)
    validation_loss = loss_on(valid_data)
    merge_lora(model)
    output = Path(args.output_dir)
    output.mkdir(parents=True, exist_ok=True)
    torch.save(model.state_dict(), output / "model.pt")
    result = dict(metadata)
    result.update({
        "name": "LuqMind LoRA fine-tuned merged checkpoint",
        "fine_tuning_method": "LoRA rank-" + str(args.rank),
        "lora_rank": args.rank,
        "lora_alpha": args.alpha,
        "fine_tuning_steps": args.steps,
        "fine_tuning_files": files,
        "fine_tuning_bytes": byte_count,
        "fine_tuning_categories": categories,
        "initial_validation_loss": initial_loss,
        "final_validation_loss": validation_loss,
        "final_training_loss": final_loss,
        "fine_tuning_seconds": round(time.monotonic() - started, 2),
        "device": device,
        "merged_for_standard_inference": True
    })
    (output / "model.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result), flush=True)


if __name__ == "__main__":
    main()

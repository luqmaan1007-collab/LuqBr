import argparse
import json
import random
from pathlib import Path

import torch
from torch import nn

ROOT = Path(__file__).resolve().parents[1]
VOCAB = 261
IM_START, IM_SEP, IM_END, FIM = 257, 258, 259, 260

def encode(text):
    return list(text.encode("utf-8"))

def load_tokens(path):
    raw = path.read_text(encoding="utf-8")
    examples = []
    for _ in range(24):
        examples.append(raw)
    stream = []
    for item in examples:
        stream.extend((IM_START, *b"system", IM_SEP))
        stream.extend(encode("You are LuqMind, a careful coding assistant. Be truthful and concise."))
        stream.append(IM_END)
        stream.extend((IM_START, *b"user", IM_SEP))
        stream.extend(encode(item))
        stream.append(IM_END)
        stream.extend((IM_START, *b"assistant", IM_SEP))
        stream.extend(encode("I will explain the concepts, provide a concrete solution, and state limitations honestly."))
        stream.append(FIM)
    return torch.tensor(stream, dtype=torch.long)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--steps", type=int, default=700)
    parser.add_argument("--output", default="artifacts/luqmind-checkpoint")
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    random.seed(args.seed)
    torch.manual_seed(args.seed)
    device = "cuda" if torch.cuda.is_available() else "cpu"
    d, heads, layers, block = 128, 4, 2, 128

    class GPT(nn.Module):
        def __init__(self):
            super().__init__()
            self.token = nn.Embedding(VOCAB, d)
            self.position = nn.Embedding(block, d)
            layer = nn.TransformerEncoderLayer(d_model=d, nhead=heads, dim_feedforward=d*4, dropout=0.0, activation="gelu", batch_first=True, norm_first=True)
            self.layers = nn.TransformerEncoder(layer, num_layers=layers)
            self.norm = nn.LayerNorm(d)
            self.output = nn.Linear(d, VOCAB, bias=False)
            self.output.weight = self.token.weight
        def forward(self, tokens):
            n = tokens.size(1)
            mask = torch.triu(torch.ones(n, n, device=tokens.device, dtype=torch.bool), diagonal=1)
            return self.output(self.norm(self.layers(self.token(tokens) + self.position(torch.arange(n, device=tokens.device).unsqueeze(0)), mask=mask)))

    tokens = load_tokens(ROOT / "training" / "corpus.txt")
    model = GPT().to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=3e-4, weight_decay=0.01)
    model.train()
    losses = []
    for step in range(args.steps):
        starts = torch.randint(0, len(tokens)-block-1, (16,))
        x = torch.stack([tokens[i:i+block] for i in starts]).to(device)
        y = torch.stack([tokens[i+1:i+block+1] for i in starts]).to(device)
        logits = model(x)
        loss = nn.functional.cross_entropy(logits.reshape(-1, VOCAB), y.reshape(-1))
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        losses.append(float(loss.detach().cpu()))
    out = Path(args.output)
    out.mkdir(parents=True, exist_ok=True)
    torch.save(model.cpu().state_dict(), out / "model.pt")
    metadata = {"model":"luqmind-v1-experimental","config":{"block_size":block,"vocab_size":VOCAB,"n_embd":d,"n_head":heads,"n_layer":layers},"parameter_count":sum(p.numel() for p in model.parameters()),"training_tokens_processed":int(args.steps*16*block),"training_bytes":int(tokens.numel()),"training_steps":args.steps,"final_loss":losses[-1],"training_data":"LuqMind authored starter corpus, repeated for smoke-scale training","warning":"Small experimental checkpoint; not frontier quality or large-scale pretraining."}
    (out / "model.json").write_text(json.dumps(metadata, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(metadata, indent=2))

if __name__ == "__main__":
    main()

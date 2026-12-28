import codecs
import json
from pathlib import Path

from .tokenizer import FIM_SUFFIX, IM_END, IM_SEP, IM_START, VOCAB_SIZE

class LocalModel:
    def __init__(self, model_dir):
        try:
            import torch
            from torch import nn
        except ImportError as exc:
            raise RuntimeError(
                "PyTorch is required for saved-checkpoint inference. "
                "Install it with: python -m pip install torch. "
                f"Original import error: {exc}"
            ) from exc
        self.torch = torch
        self.device = "cuda" if torch.cuda.is_available() else "cpu"
        root = Path(model_dir)
        metadata = json.loads((root / "model.json").read_text(encoding="utf-8"))
        config = metadata["config"]
        self.block_size = int(config["block_size"])
        vocab_size = int(config.get("vocab_size", VOCAB_SIZE))

        class GPT(nn.Module):
            def __init__(self):
                super().__init__()
                d = int(config["n_embd"])
                self.token = nn.Embedding(vocab_size, d)
                self.position = nn.Embedding(int(config["block_size"]), d)
                layer = nn.TransformerEncoderLayer(
                    d_model=d,
                    nhead=int(config["n_head"]),
                    dim_feedforward=d * 4,
                    dropout=0.0,
                    activation="gelu",
                    batch_first=True,
                    norm_first=True
                )
                self.layers = nn.TransformerEncoder(layer, num_layers=int(config["n_layer"]))
                self.norm = nn.LayerNorm(d)
                self.output = nn.Linear(d, vocab_size, bias=False)
                self.output.weight = self.token.weight

            def forward(self, tokens):
                length = tokens.size(1)
                positions = torch.arange(length, device=tokens.device).unsqueeze(0)
                hidden = self.token(tokens) + self.position(positions)
                mask = torch.triu(torch.ones(length, length, device=tokens.device, dtype=torch.bool), diagonal=1)
                hidden = self.layers(hidden, mask=mask)
                return self.output(self.norm(hidden))

        self.network = GPT().to(self.device)
        state = torch.load(root / "model.pt", map_location=self.device, weights_only=True)
        self.network.load_state_dict(state)
        self.network.eval()
        self.metadata = metadata

    def stream(self, messages, max_tokens=160):
        torch = self.torch
        tokens = []
        for message in messages[-12:]:
            tokens.extend((IM_START, *message["role"].encode("ascii"), IM_SEP))
            tokens.extend(message["content"].encode("utf-8"))
            tokens.append(IM_END)
        tokens.extend((IM_START, *b"assistant", IM_SEP))
        generated = torch.tensor([tokens[-self.block_size:]], dtype=torch.long, device=self.device)
        decoder = codecs.getincrementaldecoder("utf-8")("replace")
        stop_tokens = {FIM_SUFFIX, IM_END, IM_START, IM_SEP, 256}
        with torch.inference_mode():
            for _ in range(max(1, min(int(max_tokens), 512))):
                logits = self.network(generated[:, -self.block_size:])[:, -1, :]
                values, indices = torch.topk(logits, k=min(40, logits.size(-1)), dim=-1)
                probabilities = torch.softmax(values / 0.85, dim=-1)
                choice = torch.multinomial(probabilities, num_samples=1)
                token = int(indices.gather(-1, choice).item())
                if token in stop_tokens:
                    break
                generated = torch.cat((generated, torch.tensor([[token]], dtype=torch.long, device=self.device)), dim=1)
                if token <= 255:
                    piece = decoder.decode(bytes([token]), final=False)
                    if piece:
                        yield piece
        tail = decoder.decode(b"", final=True)
        if tail:
            yield tail

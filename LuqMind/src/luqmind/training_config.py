import json
from dataclasses import asdict, dataclass
from pathlib import Path

@dataclass
class ModelConfig:
    vocab_size: int = 257
    block_size: int = 1024
    n_layer: int = 8
    n_head: int = 8
    n_kv_head: int = 4
    n_embd: int = 512
    dropout: float = 0.0
    bias: bool = False
    ffn_multiplier: float = 4.0

    def validate(self):
        if self.vocab_size != 257:
            raise ValueError("The built-in byte tokenizer requires vocab_size=257")
        if min(self.block_size, self.n_layer, self.n_head, self.n_kv_head, self.n_embd) < 1:
            raise ValueError("Model dimensions must be positive")
        if self.n_embd % self.n_head:
            raise ValueError("n_embd must be divisible by n_head")
        if self.n_head % self.n_kv_head:
            raise ValueError("n_head must be divisible by n_kv_head")
        if self.dropout < 0 or self.dropout >= 1:
            raise ValueError("dropout must be in [0, 1)")
        if self.ffn_multiplier <= 0:
            raise ValueError("ffn_multiplier must be positive")
        return self

    @property
    def head_dim(self):
        return self.n_embd // self.n_head

    @property
    def estimated_parameters(self):
        d = self.n_embd
        kv = self.n_kv_head * self.head_dim
        hidden = int(d * self.ffn_multiplier)
        per_layer = 2 * d * d + 2 * d * kv + 3 * d * hidden
        norms = 2 * d * self.n_layer + d
        embeddings = self.vocab_size * d
        return self.n_layer * per_layer + norms + embeddings

    @classmethod
    def seven_trillion_target(cls):
        config = cls(block_size=8192, n_layer=467, n_head=256, n_kv_head=8, n_embd=32768, ffn_multiplier=4.0)
        return config.validate()

    @classmethod
    def from_json(cls, path):
        return cls(**json.loads(Path(path).read_text(encoding="utf-8"))).validate()

    def save(self, path):
        Path(path).write_text(json.dumps(asdict(self), indent=2) + "\n", encoding="utf-8")

from pathlib import Path

VOCAB_SIZE = 257
EOS_ID = 256

class ByteTokenizer:
    vocab_size = VOCAB_SIZE
    eos_id = EOS_ID

    def encode(self, text, add_eos=True):
        tokens = list(text.encode("utf-8"))
        if add_eos:
            tokens.append(EOS_ID)
        return tokens

    def decode(self, tokens):
        output = bytearray()
        for token in tokens:
            value = int(token)
            if value == EOS_ID:
                continue
            if value < 0 or value > 255:
                raise ValueError("Token id is outside the byte vocabulary")
            output.append(value)
        return output.decode("utf-8", errors="replace")

    def save(self, path):
        Path(path).write_text('{"type":"utf8-byte","vocab_size":257,"eos_id":256}\n', encoding="utf-8")

    @classmethod
    def load(cls, path):
        import json
        metadata = json.loads(Path(path).read_text(encoding="utf-8"))
        if metadata != {"type": "utf8-byte", "vocab_size": 257, "eos_id": 256}:
            raise ValueError("Unsupported tokenizer metadata")
        return cls()

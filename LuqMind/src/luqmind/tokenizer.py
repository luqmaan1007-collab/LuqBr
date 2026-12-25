from pathlib import Path
import json

BYTE_VOCAB_SIZE = 257
IM_START = 257
IM_SEP = 258
IM_END = 259
FIM_SUFFIX = 260
VOCAB_SIZE = 261
EOS_ID = 256

class ByteTokenizer:
    vocab_size = VOCAB_SIZE
    eos_id = EOS_ID
    im_start_id = IM_START
    im_sep_id = IM_SEP
    im_end_id = IM_END
    fim_suffix_id = FIM_SUFFIX

    def encode(self, text, add_eos=True):
        tokens = list(text.encode("utf-8"))
        if add_eos:
            tokens.append(EOS_ID)
        return tokens

    def encode_messages(self, messages, generation_prompt=False):
        tokens = []
        for index, message in enumerate(messages):
            role = message["role"]
            if role not in {"system", "user", "assistant"}:
                raise ValueError("Unsupported conversation role")
            tokens.extend((IM_START, *role.encode("ascii"), IM_SEP))
            tokens.extend(message["content"].encode("utf-8"))
            final_assistant = role == "assistant" and index == len(messages) - 1
            tokens.append(FIM_SUFFIX if final_assistant else IM_END)
        if generation_prompt:
            tokens.extend((IM_START, *b"assistant", IM_SEP))
        return tokens

    def decode(self, tokens):
        output = bytearray()
        for token in tokens:
            value = int(token)
            if value in {IM_START, IM_SEP, IM_END, FIM_SUFFIX, EOS_ID}:
                continue
            if value < 0 or value > 255:
                raise ValueError("Token id is outside the byte vocabulary")
            output.append(value)
        return output.decode("utf-8", errors="replace")

    def save(self, path):
        Path(path).write_text(json.dumps({
            "type": "utf8-byte-chat-v1",
            "vocab_size": VOCAB_SIZE,
            "eos_id": EOS_ID,
            "im_start_id": IM_START,
            "im_sep_id": IM_SEP,
            "im_end_id": IM_END,
            "fim_suffix_id": FIM_SUFFIX
        }, indent=2) + "\\n", encoding="utf-8")

    @classmethod
    def load(cls, path):
        metadata = json.loads(Path(path).read_text(encoding="utf-8"))
        expected = {
            "type": "utf8-byte-chat-v1",
            "vocab_size": VOCAB_SIZE,
            "eos_id": EOS_ID,
            "im_start_id": IM_START,
            "im_sep_id": IM_SEP,
            "im_end_id": IM_END,
            "fim_suffix_id": FIM_SUFFIX
        }
        if metadata != expected:
            raise ValueError("Unsupported tokenizer metadata")
        return cls()

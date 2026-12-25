import json

import pytest

from luqmind.tokenizer import ByteTokenizer, FIM_SUFFIX, IM_END, IM_SEP, IM_START, VOCAB_SIZE

def test_conversation_encoding_uses_explicit_turn_markers():
    tokenizer = ByteTokenizer()
    tokens = tokenizer.encode_messages([
        {"role": "user", "content": "Hi"},
        {"role": "assistant", "content": "Hello"}
    ])
    assert tokens[:6] == [IM_START, *b"user", IM_SEP]
    assert tokens[-1] == FIM_SUFFIX
    assert IM_END in tokens
    assert max(tokens) < VOCAB_SIZE

def test_generation_prompt_ends_with_assistant_header():
    tokens = ByteTokenizer().encode_messages(
        [{"role": "user", "content": "Solve 1+1"}],
        generation_prompt=True
    )
    assert tokens[-len([IM_START, *b"assistant", IM_SEP]):] == [IM_START, *b"assistant", IM_SEP]

def test_tokenizer_metadata_round_trip(tmp_path):
    path = tmp_path / "tokenizer.json"
    tokenizer = ByteTokenizer()
    tokenizer.save(path)
    assert ByteTokenizer.load(path).encode("hello") == tokenizer.encode("hello")

def test_tokenizer_rejects_old_metadata(tmp_path):
    path = tmp_path / "tokenizer.json"
    path.write_text(json.dumps({"type": "utf8-byte", "vocab_size": 257, "eos_id": 256}))
    with pytest.raises(ValueError):
        ByteTokenizer.load(path)

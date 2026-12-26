# Fine-tuning LuqMind

LuqMind supports full-parameter fine-tuning of an existing local checkpoint. This is a training workflow, not a claim that the current small checkpoint is a frontier model.

## Dataset format

Create a directory such as `data/finetune`. Add one or more `.jsonl` files. Each line is one conversation:

```json
{"messages":[{"role":"system","content":"You are a careful assistant."},{"role":"user","content":"Explain a Python list."},{"role":"assistant","content":"A Python list is an ordered, mutable collection."}]}
```

Use only data you have permission to train on. Prefer original, reviewed examples with clear answers. Include conversational turns, coding tasks with tested solutions, reasoning examples with verified results, multilingual examples, and data-analysis tasks with correct calculations. Remove private information, secrets, duplicated samples, spam, and untrusted tool output. Keep a held-out evaluation set that is not included in the fine-tuning directory.

## Run

Install the training extra:

```bash
pip install -e ".[train]"
```

Run fine-tuning from an existing checkpoint:

```bash
luqmind-finetune --base-dir artifacts/luqmind --data-dir data/finetune --output-dir artifacts/luqmind-finetuned --steps 1000
```

The output contains `model.pt` and `model.json`. The metadata records the base checkpoint, dataset size, training settings, and before/after validation loss. Set `--holdout` to reserve a portion of the corpus for validation (default 0.1). A lower validation loss is not proof of better real-world answers; evaluate the resulting checkpoint against a separate, human-reviewed benchmark before deployment.

## Important limits

This script fine-tunes the existing model architecture and vocabulary. It does not add new capabilities automatically, create high-quality training data, or turn a tiny model into a frontier model. Fine-tuning mostly teaches response patterns and domain behavior; broad factual and coding ability requires a much larger, diverse, legally usable pretraining corpus, adequate model capacity, and extensive evaluation. This workflow is full-parameter fine-tuning, not LoRA.

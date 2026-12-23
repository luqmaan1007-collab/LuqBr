#!/usr/bin/env python3
"""CPU-only LoRA fine-tuning for the AppSmith starter model."""
import argparse, hashlib, json, os
from pathlib import Path
MODEL_ID = "Qwen/Qwen2.5-Coder-0.5B-Instruct"
MODEL_REVISION = "ea99d3edbfc6669b8b24cbaa6a98ec0e857f0155"
MAX_LENGTH = 384

def load_rows(path):
    rows = []
    for line_no, line in enumerate(Path(path).read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        try:
            row = json.loads(line)
        except json.JSONDecodeError as exc:
            raise ValueError(f"Invalid JSON on line {line_no}: {exc}") from exc
        if not isinstance(row.get("prompt"), str) or not row["prompt"].strip():
            raise ValueError(f"Line {line_no}: prompt must be non-empty")
        if not isinstance(row.get("completion"), str) or not row["completion"].strip():
            raise ValueError(f"Line {line_no}: completion must be non-empty")
        rows.append(row)
    if len(rows) < 4:
        raise ValueError(f"Need at least 4 examples; found {len(rows)}")
    return rows

class SFTDataset:
    def __init__(self, rows, tokenizer):
        self.items = []
        for row in rows:
            prefix = tokenizer.apply_chat_template(
                [{"role": "user", "content": row["prompt"]}],
                tokenize=False, add_generation_prompt=True)
            full = tokenizer.apply_chat_template(
                [{"role": "user", "content": row["prompt"]},
                 {"role": "assistant", "content": row["completion"]}],
                tokenize=False, add_generation_prompt=False)
            prefix_ids = tokenizer(prefix, add_special_tokens=False)["input_ids"]
            full_ids = tokenizer(full, add_special_tokens=False)["input_ids"][:MAX_LENGTH]
            if len(prefix_ids) >= MAX_LENGTH:
                raise ValueError("A prompt exceeds the supported context length")
            labels = [-100] * min(len(prefix_ids), len(full_ids)) + full_ids[len(prefix_ids):]
            if not any(token != -100 for token in labels):
                raise ValueError("An example has no trainable completion tokens")
            self.items.append({"input_ids": full_ids,
                               "attention_mask": [1] * len(full_ids),
                               "labels": labels})
    def __len__(self): return len(self.items)
    def __getitem__(self, index): return self.items[index]

class PadCollator:
    def __init__(self, pad_id): self.pad_id = pad_id
    def __call__(self, features):
        import torch
        width = max(len(x["input_ids"]) for x in features)
        result = {"input_ids": [], "attention_mask": [], "labels": []}
        for item in features:
            pad = width - len(item["input_ids"])
            result["input_ids"].append(item["input_ids"] + [self.pad_id] * pad)
            result["attention_mask"].append(item["attention_mask"] + [0] * pad)
            result["labels"].append(item["labels"] + [-100] * pad)
        return {k: torch.tensor(v, dtype=torch.long) for k, v in result.items()}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--data", default="appsmith/model/seed_train.jsonl")
    parser.add_argument("--output", default="appsmith-model-cpu-adapter")
    parser.add_argument("--check-only", action="store_true")
    args = parser.parse_args()
    rows = load_rows(args.data)
    digest = hashlib.sha256(Path(args.data).read_bytes()).hexdigest()
    print(f"Dataset check: {len(rows)} authored examples; sha256={digest}")
    print(f"Model: {MODEL_ID}@{MODEL_REVISION}")
    if args.check_only:
        print("Preflight passed; model weights were not downloaded.")
        return

    import torch
    from peft import LoraConfig, TaskType, get_peft_model
    from transformers import AutoModelForCausalLM, AutoTokenizer, Trainer, TrainingArguments

    os.environ.setdefault("TOKENIZERS_PARALLELISM", "false")
    torch.set_num_threads(max(1, min(4, os.cpu_count() or 1)))
    torch.manual_seed(42)
    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID, revision=MODEL_REVISION)
    if tokenizer.pad_token_id is None: tokenizer.pad_token = tokenizer.eos_token
    tokenizer.padding_side = "right"
    base = AutoModelForCausalLM.from_pretrained(
        MODEL_ID, revision=MODEL_REVISION, torch_dtype=torch.float32,
        low_cpu_mem_usage=True)
    base.config.use_cache = False
    base.gradient_checkpointing_enable(
        gradient_checkpointing_kwargs={"use_reentrant": False})
    if hasattr(base, "enable_input_require_grads"): base.enable_input_require_grads()
    model = get_peft_model(base, LoraConfig(
        task_type=TaskType.CAUSAL_LM, r=8, lora_alpha=16, lora_dropout=0.05,
        target_modules=["q_proj", "k_proj", "v_proj", "o_proj",
                        "gate_proj", "up_proj", "down_proj"], bias="none"))
    model.print_trainable_parameters()
    training_args = TrainingArguments(
        output_dir=args.output, num_train_epochs=1,
        per_device_train_batch_size=1, gradient_accumulation_steps=2,
        learning_rate=1e-4, warmup_ratio=0.05, weight_decay=0.01,
        max_grad_norm=1.0, logging_strategy="steps", logging_steps=1,
        save_strategy="epoch", save_total_limit=1, use_cpu=True,
        fp16=False, bf16=False, gradient_checkpointing=True,
        gradient_checkpointing_kwargs={"use_reentrant": False},
        dataloader_num_workers=0, dataloader_pin_memory=False,
        report_to="none", optim="adamw_torch", seed=42, data_seed=42,
        remove_unused_columns=False)
    trainer = Trainer(model=model, args=training_args,
        train_dataset=SFTDataset(rows, tokenizer),
        data_collator=PadCollator(tokenizer.pad_token_id))
    result = trainer.train()
    trainer.save_model(args.output)
    tokenizer.save_pretrained(args.output)
    summary = {
        "model_id": MODEL_ID, "model_revision": MODEL_REVISION,
        "dataset_file": args.data, "dataset_sha256": digest,
        "examples": len(rows), "train_loss": result.training_loss,
        "train_runtime_seconds": result.metrics.get("train_runtime"),
        "device": "cpu", "adapter": "LoRA"
    }
    Path(args.output, "training_summary.json").write_text(
        json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary, indent=2))

if __name__ == "__main__":
    main()

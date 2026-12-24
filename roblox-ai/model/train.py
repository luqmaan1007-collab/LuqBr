"""Fine-tune a licensed causal language model on English Roblox/Luau examples."""
import os
from pathlib import Path
import torch
from datasets import load_dataset
from transformers import AutoModelForCausalLM, AutoTokenizer, Trainer, TrainingArguments, DataCollatorForLanguageModeling

BASE_MODEL = os.environ.get("BASE_MODEL")
OUTPUT_DIR = os.environ.get("OUTPUT_DIR", "out/luqbr-roblox-english")
DATA_FILE = Path(__file__).parent / "data" / "roblox_english.jsonl"

def main():
    if not BASE_MODEL:
        raise SystemExit("Set BASE_MODEL to a licensed causal language model before training.")
    tokenizer = AutoTokenizer.from_pretrained(BASE_MODEL)
    if tokenizer.pad_token is None:
        tokenizer.pad_token = tokenizer.eos_token
    model = AutoModelForCausalLM.from_pretrained(BASE_MODEL)
    data = load_dataset("json", data_files=str(DATA_FILE), split="train")
    def tokenize(batch):
        return tokenizer(batch["text"], truncation=True, max_length=1024)
    data = data.map(tokenize, batched=True, remove_columns=data.column_names)
    args = TrainingArguments(output_dir=OUTPUT_DIR, num_train_epochs=3,
        per_device_train_batch_size=1, gradient_accumulation_steps=8,
        learning_rate=2e-5, logging_steps=5, save_steps=100,
        save_total_limit=2, report_to="none", fp16=torch.cuda.is_available())
    trainer = Trainer(model=model, args=args, train_dataset=data,
        data_collator=DataCollatorForLanguageModeling(tokenizer=tokenizer, mlm=False))
    trainer.train()
    trainer.save_model(OUTPUT_DIR)
    tokenizer.save_pretrained(OUTPUT_DIR)
    print("Saved model to", OUTPUT_DIR)

if __name__ == "__main__":
    main()
"""LoRA fine-tuning for the English Roblox/Luau specialist adapter."""
import os
from pathlib import Path
import torch
from datasets import load_dataset
from peft import LoraConfig, get_peft_model
from transformers import AutoModelForCausalLM, AutoTokenizer, Trainer, TrainingArguments, DataCollatorForLanguageModeling

BASE_MODEL = os.environ.get("BASE_MODEL", "HuggingFaceTB/SmolLM2-360M-Instruct")
OUTPUT_DIR = os.environ.get("OUTPUT_DIR", "out/luqbr-roblox-english-lora")
DATA_FILE = Path(__file__).parent / "data" / "roblox_english.jsonl"

def main():
    tokenizer = AutoTokenizer.from_pretrained(BASE_MODEL)
    if tokenizer.pad_token is None:
        tokenizer.pad_token = tokenizer.eos_token
    dtype = torch.float16 if torch.cuda.is_available() else torch.float32
    model = AutoModelForCausalLM.from_pretrained(BASE_MODEL, torch_dtype=dtype)
    config = LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05,
        target_modules=["q_proj","k_proj","v_proj","o_proj","gate_proj","up_proj","down_proj"],
        task_type="CAUSAL_LM")
    model = get_peft_model(model, config)
    model.print_trainable_parameters()
    data = load_dataset("json", data_files=str(DATA_FILE), split="train")
    def tokenize(batch):
        return tokenizer(batch["text"], truncation=True, max_length=2048)
    data = data.map(tokenize, batched=True, remove_columns=data.column_names)
    args = TrainingArguments(output_dir=OUTPUT_DIR, num_train_epochs=5,
        per_device_train_batch_size=1, gradient_accumulation_steps=8,
        learning_rate=2e-4, logging_steps=5, save_steps=100,
        save_total_limit=3, report_to="none",
        fp16=torch.cuda.is_available(), gradient_checkpointing=True)
    trainer = Trainer(model=model, args=args, train_dataset=data,
        data_collator=DataCollatorForLanguageModeling(tokenizer=tokenizer, mlm=False))
    trainer.train()
    trainer.save_model(OUTPUT_DIR)
    tokenizer.save_pretrained(OUTPUT_DIR)
    print("Saved LoRA adapter weights to", OUTPUT_DIR)

if __name__ == "__main__":
    main()

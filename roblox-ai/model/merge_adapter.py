"""Merge a trained LoRA adapter into a standalone model directory."""
import os
from peft import PeftModel
from transformers import AutoModelForCausalLM, AutoTokenizer

base = os.environ.get("BASE_MODEL", "HuggingFaceTB/SmolLM2-360M-Instruct")
adapter = os.environ.get("ADAPTER_DIR", "out/luqbr-roblox-english-lora")
output = os.environ.get("MERGED_DIR", "out/luqbr-roblox-english-merged")
model = AutoModelForCausalLM.from_pretrained(base)
model = PeftModel.from_pretrained(model, adapter)
model = model.merge_and_unload()
model.save_pretrained(output, safe_serialization=True)
AutoTokenizer.from_pretrained(base).save_pretrained(output)
print("Merged model weights saved to:", output)

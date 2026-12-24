"""Download the permissively licensed English-focused base checkpoint."""
import os
from huggingface_hub import snapshot_download

repo = os.environ.get("BASE_MODEL", "HuggingFaceTB/SmolLM2-360M-Instruct")
destination = os.environ.get("MODEL_DIR", "models/base")
path = snapshot_download(repo_id=repo, local_dir=destination)
print("Downloaded base model files to:", path)
print("This is the upstream base checkpoint, not LuqBr fine-tuned weights.")

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

MODEL="${OLLAMA_MODEL:-qwen2.5-coder:0.5b}"

if ! command -v ollama >/dev/null 2>&1; then
  echo "Ollama is missing. Install the macOS app from https://ollama.com/download/mac"
  exit 1
fi

if ! curl -fsS http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
  echo "Starting Ollama..."
  ollama serve >/tmp/luqbr-ollama.log 2>&1 &
  for i in {1..30}; do
    if curl -fsS http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then break; fi
    sleep 1
  done
fi

if ! curl -fsS http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
  echo "Ollama did not start. Open the Ollama app and try again."
  exit 1
fi

echo "Checking model: $MODEL"
ollama pull "$MODEL"

if [ ! -d .venv ]; then
  python3 -m venv .venv
fi
source .venv/bin/activate
python -m pip install --upgrade pip
python -m pip install -r requirements.txt

echo
echo "LuqBr API: http://127.0.0.1:8765"
echo "Health:    http://127.0.0.1:8765/health"
echo "Press Ctrl+C to stop the API."
exec python -m uvicorn app:app --host 127.0.0.1 --port 8765

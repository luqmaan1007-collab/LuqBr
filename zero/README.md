# ZERO

ZERO is a local-first general-purpose AI chat application. It runs a locally hosted language model through Ollama and streams generated response chunks to the browser over Server-Sent Events.

## Capabilities

- General conversation, explanations, writing, coding help, brainstorming, and summarization.
- Multi-turn chat history in the browser.
- Actual model-generated streaming rather than simulated word-by-word output.
- Local model inference through Ollama; no hosted AI API key or per-request API bill.
- A separate SQLite knowledge store for structured facts.
- FastAPI HTTP server and browser interface.

ZERO is an application and inference server around an existing language model. It does not train a foundation model or create general intelligence from scratch. Model quality and hardware requirements depend on the model you install.

## Requirements

- Python 3.11 or newer.
- Ollama installed and running.
- Enough RAM and disk space for the selected model.

The default model is `qwen3:4b`. You can change it with `ZERO_MODEL`.

## Install Ollama and download the model

Install Ollama for macOS from https://ollama.com/download.

Then run:

```bash
ollama pull qwen3:4b
ollama serve
```

Keep Ollama running.

## Install ZERO

```bash
cd zero
python3.14 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip
pip install -e ".[dev]"
zero-server
```

Open http://127.0.0.1:8765.

## Configuration

```bash
export ZERO_MODEL=qwen3:4b
export ZERO_OLLAMA_URL=http://127.0.0.1:11434
export ZERO_DB_PATH=./zero_memory.sqlite3
```

## API

- `GET /health` — server and model configuration.
- `POST /v1/chat` — standard chat response.
- `POST /v1/chat/stream` — model-generated SSE stream with `meta`, `token`, `done`, and `error` events.
- `POST /v1/knowledge` — save a structured fact in SQLite.

## Privacy and resource use

Prompts are sent to the Ollama process configured on your machine. With the default local URL, inference runs locally. No remote model provider is used by this configuration. Local inference still consumes electricity, memory, and processing power.

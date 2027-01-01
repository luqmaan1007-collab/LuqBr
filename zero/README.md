# ZERO

ZERO is an experimental, local-first conversational intelligence prototype built around relational knowledge and explicit inference rather than a pretrained language model.

## What this prototype does

- Runs a local HTTP inference server.
- Streams assistant output over Server-Sent Events (SSE).
- Learns simple facts from natural-language statements and persists them in SQLite.
- Answers basic relationship questions using direct and transitive graph inference.
- Exposes a small browser chat interface.
- Uses only Python's standard library for the reasoning core. FastAPI and Uvicorn provide the HTTP transport.

This is a research prototype, not artificial general intelligence or superintelligence. It does not understand arbitrary language like a large language model. Its supported input grammar and inference rules are deliberately small and testable.

## Run locally

Python 3.11 or newer is recommended.

```bash
cd zero
python -m venv .venv
source .venv/bin/activate
pip install -e .
zero-server
```

Open http://127.0.0.1:8765.

Set `ZERO_DB_PATH` to choose another SQLite database location. The default is `./zero_memory.sqlite3`.

## API

- `GET /health` — health and runtime information.
- `POST /v1/chat` — non-streaming response.
- `POST /v1/chat/stream` — SSE stream with `meta`, `token`, and `done` events.
- `POST /v1/knowledge` — add a structured fact.

Example:

```bash
curl -N http://127.0.0.1:8765/v1/chat/stream \
  -H 'content-type: application/json' \
  -d '{"message":"A penguin is a bird"}'
```

## Current inference grammar

Statements:
- `A penguin is a bird.`
- `A bird can fly.`
- `A penguin cannot fly.`
- `A bird has wings.`

Questions:
- `Is a penguin a bird?`
- `Can a penguin fly?`
- `What do birds have?`

The engine supports transitive `is_a` inference and explicit negative facts. It does not assume that every property of a parent category applies to every member: exceptions must be represented explicitly.

## Design principles

1. Local-first and no mandatory cloud dependency.
2. Explicit evidence and provenance for stored facts.
3. Bounded inference with cycle protection.
4. Streaming transport independent of the reasoning engine.
5. Tests before claims of capability.
6. No hidden chain-of-thought endpoint. The API can return concise evidence summaries, not private internal reasoning traces.

## Roadmap

- Expand the controlled-language parser.
- Add confidence and provenance-aware conflict resolution.
- Add hypothesis generation with benchmarkable evaluation.
- Add isolated strategy experiments and regression tests.
- Measure latency, memory, CPU time, and energy on real hardware.

# LuqMind V1

LuqMind V1 is a local-first agent runtime and research engine. It does not ship model weights, deploy a LuqMind server, or require a GPU. For natural-language model inference it calls a user-configured, OpenAI-compatible HTTPS API. The provider performs inference; LuqMind is the client, agent shell, memory manager, and experimental virtual-parameter research environment.

## What this release is

- A configurable API client using an OpenAI-compatible `/chat/completions` endpoint.
- A mini terminal for chatting, memory management, and runtime inspection.
- Explicit, persistent SQLite memory with user-controlled additions and deletions.
- A deterministic virtual-coordinate generator.
- An experimental recursive concept-state update.
- Tests and package metadata.

## What it is not

This release is not a trained 7-trillion-parameter model. Its 7T setting describes an addressable virtual coordinate space only. The generated coordinate values are deterministic functions, not 7T independently learned weights. Virtual addressing does not create unlimited physical storage, compute, or energy. A device still performs local operations and stores its local memory database. Model inference requires a provider API and that provider's infrastructure.

## Requirements

- Python 3.11+
- No third-party Python dependencies
- An OpenAI-compatible inference API for model-backed chat

## Install

```bash
cd LuqMind
python -m pip install .
```

## Configure

Set these environment variables:

```bash
export LUQMIND_API_BASE_URL="https://your-provider.example/v1"
export LUQMIND_API_KEY="your-api-key"
export LUQMIND_MODEL="your-model-id"
```

Do not commit API keys. The API key is read from the process environment and is never written to LuqMind memory.

## Run

```bash
luqmind
```

Commands:

- `/help`
- `/status`
- `/remember <fact>`
- `/memory [search words]`
- `/forget <memory-id>`
- `/clear-context`
- `/exit`

Ordinary text is sent to the configured API. Without API configuration, the terminal remains available for local research commands and explains that model-backed chat is not configured.

## API compatibility

The client sends JSON to `{LUQMIND_API_BASE_URL}/chat/completions` with `model`, `messages`, and `stream: false`. It expects the common response shape `choices[0].message.content`. Providers may differ; use a compatible endpoint and model identifier.

## Data and privacy

The SQLite database defaults to `~/.luqmind/memory.sqlite3`. Only facts explicitly added with `/remember` are persisted. Chat messages are held in process memory for the current session and sent to the configured inference provider. Review that provider's data policy before sending private information. Use `/forget` to remove a saved fact.

## Research mathematics

For a coordinate tuple (c=(c_1,\ldots,c_n)), the virtual field derives a reproducible scalar from a keyed cryptographic hash:

`V(c;s) = 2(U(H(s || encode(c)))) - 1`

where (H) is BLAKE2b and (U) maps the digest to ([0,1)). This provides deterministic virtual addressing without allocating a dense table. It is not a learned neural weight.

The RCE prototype maintains a compact feature state (z_t). Given normalized feature vector (x_t), reward (r_t\in[0,1]), and step size (\eta\in[0,1]):

`z_(t+1) = normalize((1-eta) z_t + eta*r_t*x_t)`

This is an experimental online state update, not a proven replacement for gradient-based training and not a standalone language model.

## Verify

```bash
python -m unittest discover -s tests -v
```

## Production integration boundary

LuqMind deliberately does not proxy API traffic through a LuqMind-hosted server. Applications can use this package directly or wrap it in their own application backend. Never embed a long-lived provider API key in a public web or mobile client; use a trusted backend or short-lived provider-issued credentials for distributed applications.


## Own LuqMind API

Install the package and start the API gateway on your own computer:

```bash
export LUQMIND_API_BASE_URL="https://your-provider.example/v1"
export LUQMIND_API_KEY="your-upstream-provider-key"
export LUQMIND_MODEL="provider-model-id"
export LUQMIND_SERVER_API_KEY="generate-a-random-secret-at-least-24-characters"
luqmind-server
```

The gateway listens on `127.0.0.1:8787` by default. See [API documentation](docs/API.md) and [cross-platform client examples](docs/clients.md). It is an API you run and control, not a hosted service supplied by this repository.

The API advertises 7T virtual address-space and 500B training-token targets as research goals. It does not claim that those parameters have been trained or that those tokens have been processed. The current model response is supplied by the configured inference provider.

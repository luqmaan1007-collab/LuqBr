# LuqMind

LuqMind is an independent experimental language-model project with its own byte-level tokenizer, causal transformer, training script, local inference runtime, API-key manager, and OpenAI-compatible chat API.

The current model is a small prototype trained from the text and JSONL conversation files in `data/`. The starter corpus is split into `chat.jsonl`, `code.jsonl`, and `math.jsonl`; these are seed examples, not a large or benchmark-grade dataset. The research targets are 4 trillion learned parameters and 2 trillion verified training tokens. Neither target has been achieved. The API reports the actual parameter count and training metadata from the model artifact. Verified training totals are tracked separately and require checkpoint and dataset hashes.

## Local setup

Python 3.11 or newer is required.

```bash
cd LuqMind
python -m pip install ".[train]"
python -m luqmind.train --data-dir data --output-dir artifacts/luqmind --minutes 10
```

Start the local API:

```bash
export LUQMIND_ADMIN_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(48))')"
export LUQMIND_MODEL_DIR="artifacts/luqmind"
export LUQMIND_BIND_HOST="127.0.0.1"
export LUQMIND_PORT="8787"
luqmind-server
```

The API loads LuqMind's own weights. It does not forward prompts to an external AI provider. Conversations use explicit control tokens: `IM_START` begins a message, `IM_SEP` separates the role from its content, `IM_END` closes a non-final message, and `FIM_SUFFIX` marks the end of the assistant turn. Generation stops on the assistant end-of-turn marker or a valid stop token. The optional PyTorch dependency is used for training and inference.

## Six-hour temporary GitHub Actions gateway

Open the repository's Actions tab and run **LuqMind Train and Six-Hour Gateway**. Before running it, add a repository Actions secret named `LUQMIND_ADMIN_KEY` with a random value at least 32 characters long.

The workflow:
1. Trains the local transformer from `data/*.txt` and structured JSONL conversations in `data/`.
2. Saves the trained model as a short-retention Actions artifact.
3. Starts the LuqMind API using those local weights.
4. Creates a temporary HTTPS tunnel and writes its gateway URL to the workflow summary.
5. Keeps the gateway online for nearly six hours, until the hosted runner ends.

The URL and API-key database are temporary. The gateway stops when the Actions job ends, and keys created during that session are not a permanent hosted account service. Start a new workflow to create a new gateway session. GitHub-hosted runners are temporary CPU machines; they are not persistent production servers.

## API

All chat endpoints require a generated LuqMind API key in the bearer authorization header. The admin key is only for key management.

- `GET /health`
- `GET /v1/models`
- `POST /v1/chat/completions`
- `GET /v1/keys` — admin only
- `POST /v1/keys` — admin only
- `DELETE /v1/keys/{id}` — admin only

Example non-streaming request:

```bash
curl "$LUQMIND_GATEWAY_URL/v1/chat/completions" \
  -H "Authorization: Bearer $LUQMIND_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}]}'
```

Set `"stream": true` to receive Server-Sent Events with incremental `choices[0].delta.content` chunks, followed by `data: [DONE]`.

## Dashboard

The GitHub Pages developer console is published at:

https://luqmaan1007-collab.github.io/LuqBr/

After starting the Actions workflow, copy the temporary gateway URL from its run summary. Enter that URL and the repository's `LUQMIND_ADMIN_KEY` in the dashboard to manage API keys. Create an app key and use it in the streaming chatbot.

The dashboard is static and does not store the admin key or generated app keys in local storage. Do not expose the admin key in app clients, source code, or public logs. A temporary tunnel URL is publicly reachable; API routes are protected by bearer keys.

## Model limitations

The current network is a small byte-level causal transformer with a 261-token vocabulary, including explicit conversation control tokens. Training examples are grouped into chat, coding, and mathematics domains. The model still needs a much larger, carefully licensed and quality-filtered corpus, held-out evaluation sets, instruction tuning, and preference evaluation before it can compete with leading systems. It can learn patterns in the small included corpus, but it is not comparable to a modern general-purpose assistant. The 4T-parameter configuration is a capacity specification, not an allocated or trained model. A 4T model and 2T-token training run require large-scale distributed compute, memory, storage, energy, data governance, and a substantially larger training system.

The model is trained from scratch. No pretrained third-party AI model is downloaded or used for inference. The temporary HTTPS tunnel is networking infrastructure only, not an AI model. PhotonCore currently includes a NumPy optical-compute simulator and a hardware interface contract; no photonic hardware is connected or fabricated. The simulator is not a CPU/GPU-free production accelerator.

## Tests

```bash
python -m pip install .
python -m unittest discover -s tests -v
```

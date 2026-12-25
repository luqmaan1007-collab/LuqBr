# LuqMind API

The LuqMind API loads LuqMind's own locally trained byte-level transformer weights. It does not forward prompts to an external AI model provider. Training and inference require the optional PyTorch dependency.

## Train and start locally

```bash
cd LuqMind
python -m pip install ".[train]"
python -m luqmind.train --data-dir data --output-dir artifacts/luqmind --minutes 10
export LUQMIND_ADMIN_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(48))')"
export LUQMIND_MODEL_DIR="artifacts/luqmind"
luqmind-server
```

The server listens on `127.0.0.1:8787` by default.

## Authentication

`GET /health` is public. Chat and model routes require an app key created by the admin key manager:

`Authorization: Bearer YOUR_LUQMIND_API_KEY`

Key-management routes require the separate `LUQMIND_ADMIN_KEY`.

## Endpoints

- `GET /health`
- `GET /v1/models`
- `POST /v1/chat/completions`
- `GET /v1/keys` — admin only
- `POST /v1/keys` — admin only
- `DELETE /v1/keys/{id}` — admin only

## Chat completion

Request:

```json
{
  "model": "luqmind-v1",
  "messages": [
    {"role": "user", "content": "Hello LuqMind"}
  ],
  "stream": false
}
```

The non-streaming response uses the common `choices[0].message.content` shape.

## Streaming

Set `"stream": true` to receive Server-Sent Events. Each content event contains `choices[0].delta.content`; the stream ends with `data: [DONE]`.

```bash
curl -N "$LUQMIND_GATEWAY_URL/v1/chat/completions" \
  -H "Authorization: Bearer $LUQMIND_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","stream":true,"messages":[{"role":"user","content":"Hello"}]}'
```

## Temporary GitHub Actions gateway

Run the **LuqMind Train and Six-Hour Gateway** workflow from the Actions tab. It trains the model, uploads the checkpoint as a short-retention artifact, starts the local gateway on the next runner, and publishes a temporary HTTPS URL through a Cloudflare Quick Tunnel. The gateway URL appears in the Actions run summary.

Set a repository Actions secret named `LUQMIND_ADMIN_KEY` to a random value at least 32 characters long before running the workflow. The gateway and its SQLite API-key database disappear when the hosted runner ends. The job is temporary and not a production hosting service.

## Security

Never put the admin key in an app, frontend bundle, source control, or public log. Use generated app keys for clients, revoke exposed keys, and use a trusted backend for public applications. The temporary tunnel URL is public; bearer authentication protects API routes. The Actions runner is temporary and has no persistent service guarantee.

## Actual model status

The current implementation is a small byte-level causal transformer trained from scratch on `LuqMind/data/*.txt`. The API returns the actual parameter count and training metadata from the checkpoint. The 7T-parameter and 500B-token figures remain targets, not achieved model metrics.

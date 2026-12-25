# LuqMind API

The LuqMind API is an OpenAI-compatible REST gateway. It runs on a device you control; this project does not provide hosted infrastructure. Model generation is delegated to the configured OpenAI-compatible inference provider. LuqMind does not currently contain its own trained foundation model.

## Start

Configure the upstream model provider and a separate key for apps connecting to the LuqMind gateway:

```bash
export LUQMIND_API_BASE_URL="https://provider.example/v1"
export LUQMIND_API_KEY="upstream-provider-key"
export LUQMIND_MODEL="provider-model-id"
export LUQMIND_SERVER_API_KEY="replace-with-a-random-secret-at-least-24-characters"
export LUQMIND_BIND_HOST="127.0.0.1"
export LUQMIND_PORT="8787"
luqmind-server
```

The server binds to localhost by default. To allow other devices on your trusted LAN, set `LUQMIND_BIND_HOST=0.0.0.0` and use the computer's private LAN IP from the other device. Do not expose this unaudited development server directly to the public internet. Use HTTPS through a trusted reverse proxy, firewall restrictions, rate limiting, and secret rotation before any public deployment. The API key must never be embedded in a public mobile or web app.

## Authentication

All endpoints except `GET /health` require:

`Authorization: Bearer YOUR_LUQMIND_SERVER_API_KEY`

## Endpoints

### GET /health

Returns service health without authentication. It does not reveal provider configuration.

### GET /v1/models

Returns the LuqMind API model identifier and explicitly distinguishes design targets from verified trained state.

### POST /v1/chat/completions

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

Response follows the common chat-completions shape with `choices[0].message.content`. This release does not support streaming; send `stream: false`.

## Connect from any platform

Any platform that can make HTTPS/HTTP requests can use the same API:
- Android: Kotlin + OkHttp or Android HttpURLConnection
- iOS/macOS: Swift URLSession
- Windows: C# HttpClient, PowerShell, or WinHTTP
- Linux: curl, Python, Go, Rust
- Web: fetch()

For browser apps, set `LUQMIND_CORS_ORIGIN` to the exact trusted origin, for example `https://app.example.com`. The default origin is `null`. Native clients do not need CORS.

## curl example

```bash
curl http://127.0.0.1:8787/v1/chat/completions \
  -H "Authorization: Bearer $LUQMIND_SERVER_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}],"stream":false}'
```

## Model-scale claims

The API reports a 7T virtual address-space target and 500B training-token target as goals only. It reports no verified trained parameter count and zero verified training tokens until a real training pipeline, tokenizer, corpus accounting, and trained checkpoint exist. Virtual addresses and API metadata are not model weights or training evidence.

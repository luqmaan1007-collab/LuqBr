# LuqMind REST API

LuqMind exposes an OpenAI-compatible REST API backed by its configured LuqMind model checkpoint. The API does not require an external model-provider key when the local checkpoint is available.

## Start locally

```bash
cd LuqMind
python -m pip install ".[train]"
export LUQMIND_MODEL_DIR="artifacts/luqmind"
export LUQMIND_ADMIN_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(48))')"
luqmind-server
```

The server listens on `127.0.0.1:8787` by default.

## Browser chat authentication

The Studio creates a free browser session automatically. It uses these endpoints; users do not need to paste an API key into the chat UI:

- `POST /auth/register` with `{"username":"...","password":"..."}`
- `POST /auth/login` with the same fields
- `GET /auth/me` with `Authorization: Bearer SESSION_TOKEN`

Session tokens are accepted by the same protected API routes as generated app keys.

## REST API for games and apps

External games and apps should use an app key in the `Authorization: Bearer YOUR_APP_KEY` header. App keys are for developer integrations, not ordinary browser chat. Create and revoke app keys using the admin-only key manager:

- `GET /v1/keys`
- `POST /v1/keys` with `{"name":"My game"}`
- `DELETE /v1/keys/{id}`

Key-management routes require the separate `LUQMIND_ADMIN_KEY`.

## Endpoints

- `GET /health` — public health check
- `GET /v1/models` — model metadata
- `POST /v1/chat/completions` — OpenAI-compatible chat completion
- `POST /v1/agent/runs` — agent run; the model selects available tools and streams activity events
- `GET /v1/plugins` — connected plugin status
- `POST /v1/plugins/install`, `/connect`, `/disconnect` — plugin lifecycle
- `POST /v1/3d/generate` and `POST /v1/3d/mesh` — 3D generation
- `POST /v1/media/audio` — audio generation
- `POST /v1/roblox/scene` — Roblox scene package generation
- `GET /v1/models`

## Chat completion

```bash
curl "$LUQMIND_GATEWAY_URL/v1/chat/completions" \
  -H "Authorization: Bearer $LUQMIND_APP_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}]}'
```

## Agent run

Use the agent endpoint when you want LuqMind to decide which connected tools to call:

```bash
curl -N "$LUQMIND_GATEWAY_URL/v1/agent/runs" \
  -H "Authorization: Bearer $LUQMIND_APP_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","stream":true,"messages":[{"role":"user","content":"Create a small platform game"}]}'
```

The stream emits `run.started`, `tool.started`, `tool.completed`, `tool.failed`, `assistant.delta`, and `run.completed` events.

## Provider keys

Basic local text chat uses the local LuqMind checkpoint and does not need a third-party provider key. Some optional capabilities, such as hosted image, video, audio, or vision generation, may require a configured provider. A provider key is needed only for that provider-backed capability; it is not the same as the user's LuqMind app key.

## Temporary GitHub Actions gateway

The Actions gateway is temporary. Its URL and local database disappear when the hosted runner ends. Do not treat it as permanent production hosting.

## Security

Never put `LUQMIND_ADMIN_KEY` in a frontend bundle or public source control. Use per-app bearer keys for external clients and keep them on a trusted backend. Browser sessions are intended for Studio use. A public deployment should use HTTPS, rate limits, origin restrictions, and persistent storage.

## Model status

The current checkpoint is a small experimental byte-level transformer. The large parameter and token counts shown as research targets are not achieved model metrics. Tool execution is agent orchestration around the model; it does not mean the underlying checkpoint is a large frontier model.

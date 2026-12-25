# LuqMind Developer Console

The static developer console is published with GitHub Pages and provides gateway connection, API key creation and revocation, a chat playground, and cross-platform request examples.

## Run the gateway

Install LuqMind and configure an OpenAI-compatible inference provider:

```bash
cd LuqMind
python -m pip install .
export LUQMIND_API_BASE_URL="https://YOUR_PROVIDER/v1"
export LUQMIND_API_KEY="YOUR_PROVIDER_KEY"
export LUQMIND_MODEL="YOUR_PROVIDER_MODEL"
export LUQMIND_ADMIN_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(48))')"
export LUQMIND_BIND_HOST="0.0.0.0"
export LUQMIND_PORT="8787"
export LUQMIND_CORS_ORIGIN="https://luqmaan1007-collab.github.io"
luqmind-server
```

The admin key controls API-key creation, listing, and revocation. Keep it only on the gateway host. The gateway stores only SHA-256 hashes of issued API keys in `~/.luqmind/api_keys.sqlite3`. A newly created key is returned once. Store client keys in an OS secure store or a backend secret manager.

For local-only testing, use `LUQMIND_BIND_HOST=127.0.0.1` and set `LUQMIND_CORS_ORIGIN` to the exact origin of your local dashboard. For a remote gateway, put it behind HTTPS, authentication-aware rate limiting, firewall rules, and a reverse proxy. Do not expose the development HTTP server directly to the public internet.

## API key management

- `POST /v1/keys` with admin bearer authentication and JSON `{"name":"My app"}` creates a key.
- `GET /v1/keys` lists key metadata, never secret values.
- `DELETE /v1/keys/{id}` revokes a key.
- `POST /v1/chat/completions` accepts an issued key.
- `GET /v1/models` lists the API model metadata.

## GitHub Actions

The Pages workflow publishes the static dashboard. Add the gateway URL and admin key as repository or environment secrets only if a workflow genuinely needs them. Never inject either secret into the static Pages build: all content published by Pages is public.

## Model status

The 7-trillion-parameter and 500-billion-token values remain research targets. The current gateway forwards requests to the configured upstream model provider. It does not contain independently trained LuqMind weights or a verified training corpus.

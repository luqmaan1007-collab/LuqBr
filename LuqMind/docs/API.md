# LuqMind REST API

LuqMind exposes an OpenAI-compatible REST API backed by its configured LuqMind checkpoint.

## Chat without an API key

The LuqMind web app creates a private guest account and session automatically with `POST /auth/register`. Users do not paste API keys into the chat UI. The browser stores the session token and normal chat uses it for the agent and its tools.

## REST API for games and apps

External games and apps use a dedicated app key in the `Authorization: Bearer YOUR_APP_KEY` header. This is separate from ordinary chat sign-in and keeps public clients from sharing an administrator credential.

- `GET /health`
- `GET /v1/models`
- `POST /v1/chat/completions`
- `POST /v1/agent/runs`
- `GET /v1/plugins`
- `POST /v1/plugins/install`, `/connect`, `/disconnect`
- `POST /v1/files` and `GET /v1/files/{id}`
- `POST /v1/3d/mesh` and `POST /v1/3d/generate`
- `POST /v1/media/audio`

## Example

```bash
curl "$LUQMIND_GATEWAY_URL/v1/chat/completions" \
  -H "Authorization: Bearer $LUQMIND_APP_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}]}'
```

For agent mode, call `/v1/agent/runs` with the same message array and `"stream": true`. The server streams tool activity and assistant text.

## API keys and provider keys

A LuqMind app key is required for external integrations so a random website cannot consume your hosted model or access another user's workspace. It is not required for ordinary chat in the LuqMind web app. The admin key is only for key management and must never be shipped to a game or browser client.

Third-party provider keys are optional integrations, not a requirement for normal chat. The bundled offline sound-effect tool synthesizes WAV effects without a provider key. 3D tools use the local mesh checkpoint or a procedural Blender-compatible generator; photorealistic quality is not guaranteed. Other external services may require their own credentials.

## Roblox and plugins

Roblox is a connected capability, not a standalone chat page. Roblox-specific tools are exposed to the agent only while the Roblox Studio bridge is connected. There is no separate Roblox workspace page; the user asks in chat and the agent chooses the bridge tools. The user asks for an action in chat; the agent selects the connected tool. The Studio bridge still requires installation in Roblox Studio and the required Studio permissions.

## Model limitations

The current checkpoint is a small experimental byte-level transformer. It is not comparable to ChatGPT or Claude, and it may fail to follow instructions or maintain language reliably. A language prompt helps guide it but cannot replace multilingual instruction tuning and evaluation. The 4T-parameter and 2T-token figures are research targets, not achieved metrics.

The GitHub Actions gateway is temporary and is not permanent production hosting.\n\n## Chat-first interface\n\nThe web app has only Chat, Plugins, and Settings. Tool execution is initiated by the agent from chat. Generated HTML files are surfaced as artifacts with an in-chat preview. The terminal tool uses Docker with networking disabled, a read-only container filesystem, resource limits, and only the current project workspace mounted.\n
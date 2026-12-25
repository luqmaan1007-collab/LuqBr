# LuqMind media providers and Roblox permissions

LuqMind does not invent model weights. Media and learned 3D features are adapters to separately hosted or locally hosted providers. Configure the provider URL, key and model in the API server environment. Keep secrets on the backend; never put provider keys in GitHub Pages JavaScript.

## Provider environment

| Capability | Environment variables | Request |
|---|---|---|
| Vision | `LUQMIND_VISION_URL`, `LUQMIND_VISION_API_KEY`, `LUQMIND_VISION_MODEL` | `POST /v1/vision/analyze` with `image_base64`, `mime_type`, optional `prompt`; OpenAI-compatible chat-completions vision endpoint |
| Image generation | `LUQMIND_IMAGE_URL`, `LUQMIND_IMAGE_API_KEY`, optional `LUQMIND_IMAGE_MODEL` | `POST /v1/media/images`; OpenAI-compatible `/images/generations` |
| Audio generation | `LUQMIND_AUDIO_URL`, `LUQMIND_AUDIO_API_KEY`, optional `LUQMIND_AUDIO_MODEL` | `POST /v1/media/audio`; OpenAI-compatible `/audio/speech`; response is base64 audio |
| Video generation | `LUQMIND_VIDEO_URL`, `LUQMIND_VIDEO_API_KEY`, optional `LUQMIND_VIDEO_MODEL` | `POST /v1/media/video`; provider-specific JSON endpoint |
| Learned 3D generation | `LUQMIND_THREE_D_URL`, `LUQMIND_THREE_D_API_KEY`, optional `LUQMIND_THREE_D_MODEL` | `POST /v1/3d/generate`; provider-specific JSON endpoint |

Use the provider's documented base URL and schema. The video and 3D adapters send a simple `{prompt, options, model?}` JSON payload; providers with different APIs need a small adapter. `GET /v1/capabilities` reports which providers are configured. Missing providers return an explicit configuration error; the system does not silently substitute procedural meshes for learned generation.

## Project execution

The project agent chooses MCP tools from the live tool list, writes into a per-user workspace, validates, runs tests when an isolated runner is configured, applies fixes and packages a ZIP. It is limited to twelve tool calls per run. Static validation is not represented as test execution.

To enable Python project tests, install Docker and set `LUQMIND_PYTHON_SANDBOX_IMAGE` to a trusted Python image containing the project's dependencies. The runner disables networking, uses memory/CPU/process limits and mounts only the project workspace. Without Docker and an image, tests report `unavailable`; they are not run on the host.

## Roblox Studio permissions

Set `LUQMIND_ROBLOX_PERMISSIONS` to a JSON array of operator-approved permission names. Supported names:

- `execute_luau`
- `read_instances`
- `create_instances`
- `edit_scripts`
- `delete_instances`
- `play_test`
- `stop_test`
- `insert_assets`
- `read_script_source`
- `write_script_source`
- `http_bridge`

For example, `LUQMIND_ROBLOX_PERMISSIONS='["execute_luau","read_instances","create_instances"]'`.

The MCP tool `roblox_permission_status` displays the configured grants. `roblox_execute_luau` requires `execute_luau`, Docker, and `LUQMIND_LUAU_SANDBOX_IMAGE`; it executes Luau in a network-disabled container and is not execution inside Studio. Other listed permissions describe operations intended for a future connected Studio bridge. A configured permission is not proof that the Studio bridge is installed or connected. LuqMind cannot bypass Roblox Studio security prompts or grant permissions inside Studio. Destructive operations must require confirmation in the Studio bridge.

## Security

Never grant `execute_luau` to untrusted users. Use a dedicated, trusted container image; pin it by digest in production. Provider and bridge credentials must be stored as server-side secrets. The API endpoints are bearer-key protected, but a public tunnel should still be treated as an internet-facing service.

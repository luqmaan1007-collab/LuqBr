# LuqMind 3D Model and Roblox Studio Bridge

## 3D model controller

LuqMind exposes a model-controlled 3D generation tool. The language model chooses the prompt, quality options, refinement request, and whether to export the result. The configured 3D provider must be a real pretrained 3D model service that returns a GLB artifact. The adapter does not pretend that procedural meshes are learned generation.

Configure these backend environment variables:

- LUQMIND_THREE_D_URL: provider endpoint accepting JSON with prompt, options, and optional model.
- LUQMIND_THREE_D_API_KEY: secret key, stored only on the backend.
- LUQMIND_THREE_D_MODEL: exact pretrained model identifier.

The provider response must contain one of:

- glb_base64: base64-encoded GLB bytes.
- model_base64: base64-encoded GLB bytes.
- download_url: HTTPS URL to a GLB file.

The model controller validates the file signature, size, and response shape. A provider URL must use HTTPS. The 3D endpoint returns a downloadable GLB and metadata. Provider-specific request formats may need a small adapter.

## Training a local 3D model

A local training baseline is not yet a photorealistic 3D foundation model. Real photorealistic quality requires licensed 3D assets, texture/material supervision, substantial compute, and validated model weights. LuqMind must not label a procedural mesh or an untrained network as trained photorealistic generation.

## Roblox Studio plugin

The prebuilt plugin is at LuqMind/roblox-plugin/LuqMindStudioBridge.lua.

1. Start the LuqMind API on the same computer as Roblox Studio.
2. In Roblox Studio, enable HTTP requests in Game Settings > Security.
3. Install the Lua file as a local plugin through Studio's Plugin Management.
4. Open the Plugins tab and click LuqMind Bridge.
5. Set the API base URL (normally http://127.0.0.1:8000) and paste a LuqMind API key.
6. Connect. LuqMind jobs queued by the API are inserted into Workspace. Use Studio's undo history to revert generated objects.

The plugin only inserts bounded, anchored Part objects and does not execute arbitrary Luau from the model. Studio still requires the user to enable HTTP requests and install/authorize the plugin. A remote LuqMind gateway must be reachable from Studio; a local URL only works when LuqMind runs on the same computer.

## API bridge

- POST /v1/roblox/bridge/jobs queues a validated scene command.
- GET /v1/roblox/bridge/next lets the installed plugin retrieve the next job.
- POST /v1/roblox/bridge/result reports whether insertion succeeded.

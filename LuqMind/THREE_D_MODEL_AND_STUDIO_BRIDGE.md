# LuqMind 3D, Animation and Roblox Studio

## Local 3D ONNX model

The 3D generator uses the existing model library and does not require an external 3D generation API.

Place the intended ONNX model in:

`~/.luqmind/models/3d/`

The runtime automatically discovers a single model in that folder. If several models are present, name the intended file with `3d` in its filename. A matching JSON sidecar may specify `input_name` and `output_name`.

The current adapter supports text/string inputs, byte-token inputs, OBJ text outputs, and Nx3 point-cloud outputs. Other model contracts require a model-specific adapter; LuqMind reports an unsupported contract instead of silently switching to an API or a procedural mesh. Install the runtime with:

`pip install '.[onnx3d]'`

The generated OBJ is structurally validated, rendered in isolated Blender, visually checked by Qwen-VL, and delivered with a ZIP package. A Qwen pass is required before the result is marked approved.

## Animation tool

The `animation_generate` tool creates animation scenes for game and app workflows. LuqMind supplies a Blender Python scene script with keyframes. The script runs in a network-disabled Docker container and produces:

- Animated GLB for compatible game engines and app runtimes.
- MP4 rendered preview.
- PNG review frame.
- Editable BLEND project.

The files are structurally checked and Qwen-VL reviews the representative frame. A single frame does not prove motion continuity; the result states that limitation.

## Artifact review and downloads

Every MCP tool result receives a private Qwen audit of its structured result. Generated images, sampled MP4 frames and WAV spectrograms are also sent to Qwen-VL when the host has FFmpeg available. WAV files receive RIFF/WAVE validation and a spectrogram review; Qwen-VL does not directly listen to audio. Every generated WAV, animation file, model file and package receives an authenticated download URL. Individual artifacts up to 80 MB are supported.

## Roblox Studio plugin

The prebuilt plugin is at `LuqMind/roblox-plugin/LuqMindStudioBridge.lua`.

1. Start the LuqMind API on the same computer as Roblox Studio.
2. In Roblox Studio, enable HTTP requests in Game Settings > Security.
3. Install the Lua file as a local plugin through Studio's Plugin Management.
4. Open the Plugins tab and click LuqMind Bridge.
5. Set the API base URL and paste a LuqMind API key.
6. Connect. LuqMind jobs queued by the API are inserted into Workspace. Use Studio's undo history to revert generated objects.

The plugin only inserts bounded, anchored Part objects and does not execute arbitrary Luau from the model. Studio still requires the user to enable HTTP requests and install/authorize the plugin.

## API bridge

- POST /v1/roblox/bridge/jobs queues a validated scene command.
- GET /v1/roblox/bridge/next lets the installed plugin retrieve the next job.
- POST /v1/roblox/bridge/result reports whether insertion succeeded.

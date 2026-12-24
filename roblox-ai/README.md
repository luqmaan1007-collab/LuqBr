# LuqBr Roblox AI Studio

A Roblox Studio plugin connected to an AI server running locally on your Mac. It uses Ollama for local model inference; no Hugging Face, Cloudflare, hosted API, or API key is required.

## Features
- Dockable Studio chatbot with streamed responses.
- Generate low-poly polygon meshes and insert them into Workspace using Roblox EditableMesh.
- Generate multi-script Roblox game starter projects.
- Luau staging permission defaults to ASK EVERY TIME. Always Allow is an explicit opt-in saved in plugin settings.
- The model runs on your Mac through Ollama. Your prompts stay on your machine while using the local setup.

## Mac setup

### 1. Install Ollama
Download and install the macOS app from https://ollama.com/download/mac. Open it once so the local Ollama service is available.

### 2. Start the LuqBr server
Open Terminal and run:

```sh
git clone -b feature/roblox-ai-studio https://github.com/luqmaan1007-collab/LuqBr.git
cd LuqBr/roblox-ai/mac-server
chmod +x start.sh
./start.sh
```

The first run downloads the compact `qwen2.5-coder:0.5b` model and installs the small Python API dependencies. It can take a while. Keep this Terminal window open while using the plugin. To stop the API, press Ctrl+C.

The API listens only on your Mac at `http://127.0.0.1:8765`. It is not public on the internet. Your Mac must be on and the server running for the plugin to work.

### 3. Connect Roblox Studio
1. Open Roblox Studio on the same Mac.
2. Enable **Game Settings → Security → Allow HTTP Requests** if Studio asks for it.
3. Open **Plugins → LuqBr AI**.
4. The URL field defaults to `http://127.0.0.1:8765`; leave it as-is.
5. Keep the model field as `qwen2.5-coder:0.5b` and press **CONNECT**.

Check the server in a browser at http://127.0.0.1:8765/health. The interactive local API docs are at http://127.0.0.1:8765/docs.

## API endpoints
- GET `/health`
- GET `/v1/models`
- POST `/v1/chat`
- GET `/v1/chat/:id/stream?after=0`
- POST `/v1/model` for validated polygon mesh blueprints
- POST `/v1/game` for multi-script Roblox starter projects

## Notes and limits
- This is a small 0.5B parameter model to keep local storage and memory use lower on an 8 GB Mac. It will be less capable than larger hosted models and may produce incorrect or incomplete Luau.
- Mesh generation is intentionally limited to low-poly output for this small model.
- The server binds to loopback (127.0.0.1), so other devices cannot connect to it. A public URL would require a separate tunnel or hosting setup.
- Generated Luau is returned as text and staged into Studio only after your permission choice. Review generated code before running it.
- EditableMesh requires the relevant Roblox Studio support and permissions.

## Model
The default model is `qwen2.5-coder:0.5b`, downloaded and managed by Ollama. You can change the model field in the plugin to another model already installed in Ollama, provided your Mac has enough memory and storage.

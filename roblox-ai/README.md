# LuqBr Roblox AI Studio

LuqBr runs its AI locally on your Mac using Ollama. The browser interface communicates with the local FastAPI server. Roblox Studio plugins cannot reliably make HTTP requests to private/reserved IP addresses such as 127.0.0.1, so the Studio plugin is now a paste/import helper rather than an API client.

## Features
- Local browser chatbot for Roblox Studio, Luau and game design.
- Generate multi-script Roblox game starter projects and copy each script separately.
- Generate low-poly EditableMesh JSON blueprints and import them through the Studio helper plugin.
- No hosted AI API, API key, Cloudflare tunnel or public server.
- Generated code is not executed automatically. Review scripts before pressing Play.

## 1. Start the local Mac server

Install Ollama from https://ollama.com/download/mac and open it. Then run:

```sh
cd "$HOME/LuqBr/roblox-ai/mac-server"
./start.sh
```

Keep this Terminal window open. The first run downloads the configured model and installs Python dependencies.

## 2. Open the local AI browser

Open this address in Safari or another browser on the same Mac:

http://127.0.0.1:8765

Use the tabs:
- **AI Chat** — ask questions and iterate with conversation history.
- **Build Game** — generate separate Luau scripts. Use each Copy code button.
- **3D Model** — generate a mesh blueprint and copy its JSON.

The server stays bound to 127.0.0.1 and is not exposed to the internet.

## 3. Install the Studio helper plugin

The plugin source is `roblox-ai/plugin.lua`. In Roblox Studio, create a local plugin using the Studio plugin workflow and paste this source into it. Restart Studio if needed. The plugin toolbar is named **LuqBr AI**.

The helper has three target modes:
- Script → ServerScriptService
- LocalScript → StarterPlayerScripts
- ModuleScript → ReplicatedStorage

Copy a generated script from the browser, paste it into the helper, select the appropriate target, then click **STAGE SCRIPT**. For 3D models, copy the complete JSON blueprint into the helper and click **INSERT 3D MESH JSON**.

The helper never calls 127.0.0.1 and does not execute generated scripts automatically. Review staged code and generated geometry before testing or publishing.

## API endpoints
- GET `/` — local browser interface
- GET `/health`
- GET `/v1/models`
- POST `/v1/chat`
- GET `/v1/chat/:id/stream?after=0`
- POST `/v1/model`
- POST `/v1/game`
- GET `/docs`

## Limits
The default `qwen2.5-coder:0.5b` model is small to suit an 8 GB Mac. It may produce incomplete or incorrect code. Mesh generation is limited to low-poly geometry. EditableMesh support depends on Roblox Studio permissions and platform availability.

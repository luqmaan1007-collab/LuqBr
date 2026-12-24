# LuqBr Roblox AI Studio

A Roblox Studio plugin plus companion API for English-language game development, Luau assistance, streamed chat, and AI-generated polygon meshes.

## Features
- Dockable Studio chatbot with streamed response polling.
- Generate arbitrary polygon geometry from indexed vertices and triangle faces, then insert a MeshPart into Workspace.
- Generate multi-script Roblox game starter projects.
- Luau staging permission defaults to ASK EVERY TIME. Always Allow is an explicit opt-in saved in plugin settings.
- English-focused model fine-tuning workflow with downloadable base checkpoint and LoRA adapter weights.

## Polygon mesh generation
The model returns `vertices` (local-space XYZ arrays) and `triangles` (1-based vertex-index triples). The API validates limits and indices. The Studio plugin creates an EditableMesh using AssetService, adds vertices and triangles, converts it to a MeshPart, and inserts it into Workspace.
Roblox documents EditableMesh limits of 60,000 vertices and 20,000 triangles. This plugin uses those as hard upper bounds. EditableMesh is supported in Studio plugins; published experiences may need the Mesh / Image APIs security setting enabled. See [Roblox EditableMesh documentation](https://create.roblox.com/docs/reference/engine/classes/EditableMesh).

## API
Requires Node.js 20+.
~~~sh
cd roblox-ai/api
npm install
MODEL_BASE_URL=http://127.0.0.1:8000/v1 MODEL_NAME=luqbr-roblox-english node server.js
~~~
Set `MODEL_API_KEY` for an authenticated OpenAI-compatible inference server and `API_TOKEN` to protect a public API. The API does not include an inference server by itself.

## Install the Studio plugin
Copy `plugin.lua` into the Roblox Studio Plugins folder, restart Studio, open Plugins > LuqBr AI, and enter the API URL. Enable HTTP Requests in Studio. Use HTTPS for a remotely hosted API.

## Model weights and training
The repository does not pretend to contain trained custom weights. The base checkpoint is downloaded from Hugging Face when requested; training creates real LoRA adapter weights in `out/`. The chosen base, SmolLM2-360M-Instruct, is Apache-2.0 and described by its publisher as primarily English; it is not an exclusively-English pretrained model. The specialist fine-tuning data in this repository is English-only. See [base model card](https://huggingface.co/HuggingFaceTB/SmolLM2-360M-Instruct).

~~~sh
cd roblox-ai/model
pip install -r requirements.txt
python download_weights.py
python train.py
~~~

Optional: merge adapter weights into a standalone checkpoint:
~~~sh
python merge_adapter.py
~~~
Set `BASE_MODEL`, `MODEL_DIR`, `ADAPTER_DIR`, and `MERGED_DIR` to override defaults. The small starter dataset is only a smoke-test seed; expand it with reviewed, rights-cleared English Roblox Studio, Luau, and mesh-generation examples before expecting strong specialist results. Training requires suitable compute. Do not commit large model binaries to Git; publish trained checkpoints as model artifacts or a model-hosting repository.

## Endpoints
- GET `/health`
- GET `/v1/models`
- POST `/v1/chat`
- GET `/v1/chat/:id/stream?after=0`
- POST `/v1/model` for polygon mesh blueprints
- POST `/v1/game` for multi-script Roblox projects

This is an initial implementation. Validate generated scripts and meshes in Studio before using them in a published experience.

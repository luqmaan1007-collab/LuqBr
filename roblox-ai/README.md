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


## Cloudflare-hosted model server (primary deployment)

The primary server is in `roblox-ai/cloudflare`. It uses pretrained model weights hosted by Cloudflare Workers AI; large weight files are not committed to Git. The default is the code-specialized `@cf/qwen/qwen2.5-coder-32b-instruct`. Other supported model IDs can be entered in the Studio plugin. These are provider-trained multilingual models, not a newly trained English-only LuqBr checkpoint. The system prompt constrains the assistant to English and Roblox development.

### Public Cloudflare deployment (no API keys in GitHub or Studio)

The Worker is intentionally public: the Roblox Studio plugin does not ask for an API key, bearer token, or Cloudflare credentials. Cloudflare Workers AI runs through the Worker private AI binding. The public API applies an approximate per-IP limit of 8 inference requests per minute using Cloudflare Rate Limiting. Because this endpoint is public, anyone who discovers its URL can use the shared AI allowance; monitor usage and disable the Worker if abused.

Deploy without creating API-token secrets:
1. Open Cloudflare Dashboard > Workers & Pages > Create application > GitHub.
2. Connect repository luqmaan1007-collab/LuqBr and select branch feature/roblox-ai-studio.
3. Set the Worker root directory to roblox-ai/cloudflare.
4. Use the Wrangler configuration in that directory and deploy. Cloudflare Git integration builds and deploys on pushes; it authenticates through the dashboard connection, not a token committed to this repository.
5. Copy the generated workers.dev URL into the plugin Public Cloudflare Worker URL field. No token field is needed.

Cloudflare documents Git-based Worker deployment at https://developers.cloudflare.com/workers/ci-cd/builds/ and rate limiting at https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/. Workers AI inference uses the account AI binding and may consume free allocation or paid usage. A public endpoint cannot guarantee that only you use the allowance.

### Polygon mesh generation

The model endpoint returns bounded vertex and triangle arrays. The plugin creates an `EditableMesh`, adds every vertex and triangle, converts it to a `MeshPart`, and inserts it into Workspace. Roblox documents the API at https://create.roblox.com/docs/reference/engine/classes/EditableMesh. For published experiences, Mesh/Image APIs must be enabled in Experience Settings > Security; Roblox also applies asset ownership and memory constraints.

### Actual custom weights vs hosted pretrained weights

This deployment loads Cloudflare-hosted pretrained model weights at inference time; it does not fabricate a custom checkpoint. A Roblox-specific English-only fine-tune needs a compatible base model, a reviewed English training corpus, an actual LoRA training run, and the resulting `adapter_config.json` and `adapter_model.safetensors` uploaded to a compatible Workers AI fine-tune. Cloudflare LoRA adapters must be under 300 MB and use supported base models. The plugin/API now pass an optional adapter ID when the Mistral LoRA base model is selected. No custom LuqBr adapter weights are included yet; the adapter must first be trained and uploaded to your Cloudflare account. The existing `roblox-ai/model/train.py` is a starter local fine-tuning script, not a finished LoRA export pipeline.

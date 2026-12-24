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

### Deploy from GitHub Actions

Add these repository Actions secrets:
- `CF_API_TOKEN`: Cloudflare API token with Workers Scripts edit and Workers AI permissions.
- `CF_ACCOUNT_ID`: Cloudflare account ID.
- `LUQBR_API_TOKEN`: a long random API bearer token used by the Studio plugin.

Run the **Deploy LuqBr AI to Cloudflare** workflow, or push a change to this branch under `roblox-ai/cloudflare/`. The workflow deploys Worker `luqbr-roblox-ai` and provisions its API_TOKEN secret. Cloudflare account setup and usage/billing limits remain under the account owner's control. Workers AI has a daily free allocation and paid usage above it; check current Cloudflare pricing before heavy use.

After deployment, copy the worker URL from the workflow log or Cloudflare dashboard. In Studio, open Plugins > LuqBr AI and enter:
- API URL: your `https://luqbr-roblox-ai.<account-subdomain>.workers.dev` URL
- API access token: the exact `LUQBR_API_TOKEN` value
- Cloudflare model ID: one of the model IDs returned by the CONNECT button.

The **CONNECT** button checks the API and lists model IDs. The plugin stores URL, token, model ID, and optional LoRA adapter ID in local plugin settings. To use a custom adapter, select the Mistral LoRA base model and enter the fine-tune ID in the optional adapter field after uploading your adapter weights to Workers AI.

### Polygon mesh generation

The model endpoint returns bounded vertex and triangle arrays. The plugin creates an `EditableMesh`, adds every vertex and triangle, converts it to a `MeshPart`, and inserts it into Workspace. Roblox documents the API at https://create.roblox.com/docs/reference/engine/classes/EditableMesh. For published experiences, Mesh/Image APIs must be enabled in Experience Settings > Security; Roblox also applies asset ownership and memory constraints.

### Actual custom weights vs hosted pretrained weights

This deployment loads Cloudflare-hosted pretrained model weights at inference time; it does not fabricate a custom checkpoint. A Roblox-specific English-only fine-tune needs a compatible base model, a reviewed English training corpus, an actual LoRA training run, and the resulting `adapter_config.json` and `adapter_model.safetensors` uploaded to a compatible Workers AI fine-tune. Cloudflare LoRA adapters must be under 300 MB and use supported base models. The plugin/API now pass an optional adapter ID when the Mistral LoRA base model is selected. No custom LuqBr adapter weights are included yet; the adapter must first be trained and uploaded to your Cloudflare account. The existing `roblox-ai/model/train.py` is a starter local fine-tuning script, not a finished LoRA export pipeline.

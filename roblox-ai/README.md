# LuqBr Roblox AI Studio

A Roblox Studio plugin plus companion API for English-language game development, Luau assistance, streamed chat, and procedural 3D model creation.

## Architecture
- Studio plugin: dockable chatbot, streamed transcript, model insertion, script staging, and Luau execution controls.
- Node API: session polling endpoints because Roblox Studio HttpService does not expose a streaming response reader.
- English Roblox model: fine-tuning pipeline and English seed dataset. This branch does not contain trained weights; training needs a licensed base causal language model and suitable compute.
- Geometry generator: validated JSON blueprints become anchored Roblox Parts grouped in a Model. This initial version is procedural part geometry, not photorealistic mesh synthesis.

## Run API
Requires Node.js 20+.
~~~sh
cd roblox-ai/api
npm install
MODEL_BASE_URL=http://127.0.0.1:8000/v1 MODEL_NAME=roblox-english node server.js
~~~
Set MODEL_API_KEY for an authenticated OpenAI-compatible inference server. Without a model endpoint, chat reports that configuration is missing; procedural model generation uses a local starter blueprint. Set API_TOKEN to protect a public deployment. Use HTTPS and enable HTTP Requests in Studio.

## Install plugin
Put plugin.lua in the Roblox Studio Plugins folder, restart Studio, open Plugins > LuqBr AI, and enter the API URL.

## Permission behavior
Luau execution defaults to ASK EVERY TIME. On execution, the plugin shows a confirmation. Choosing Always Allow stores an explicit opt-in in Studio plugin settings; it is never enabled silently. The selected script is staged in ServerScriptService and Studio remains responsible for runtime execution.

## Endpoints
- GET /health
- GET /v1/models
- POST /v1/chat returns a sessionId
- GET /v1/chat/:id/stream?after=0 returns incremental chunks
- POST /v1/model returns a validated part blueprint
- POST /v1/plan returns a starter game plan
- POST /v1/game generates a structured Roblox project with server, client, and module scripts

## Train
~~~sh
cd roblox-ai/model
pip install -r requirements.txt
BASE_MODEL=YOUR_LICENSED_CAUSAL_LM python train.py
~~~
Add reviewed, rights-cleared English examples to data/roblox_english.jsonl. Do not redistribute proprietary model weights or copyrighted corpora without permission.

This is an initial implementation: a polished game still requires Studio testing, asset work, balancing, security review, and publishing by the developer.
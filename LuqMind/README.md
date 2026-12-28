# LuqMind

LuqMind is an independent experimental language-model project with its own byte-level tokenizer, causal transformer, training script, local inference runtime, API-key manager, and OpenAI-compatible chat API.

The current model is a small prototype trained from the text and JSONL conversation files in `data/`. The starter corpus includes chat, code, math, Roblox, 3D polygon modeling, design, animation, typography, sound-design and multilingual JSONL seed examples. These examples are a small starting corpus, not a large or benchmark-grade dataset. The research targets are 4 trillion learned parameters and 2 trillion verified training tokens. Neither target has been achieved. The API reports the actual parameter count and training metadata from the model artifact. Verified training totals are tracked separately and require checkpoint and dataset hashes.

## Local setup

Python 3.11 or newer is required.

```bash
cd LuqMind
python -m pip install ".[train]"
python -m luqmind.train --data-dir data --output-dir artifacts/luqmind --minutes 10 --layers 3 --heads 8 --width 512
```

Start the local API:

```bash
export LUQMIND_ADMIN_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(48))')"
export LUQMIND_MODEL_DIR="artifacts/luqmind"
export LUQMIND_BIND_HOST="127.0.0.1"
export LUQMIND_PORT="8787"
luqmind-server
```

The API loads LuqMind's own weights when using the local backend. A separately configured chat provider may be used for chat and must be disclosed by the API capabilities response. Conversations use explicit control tokens: `IM_START` begins a message, `IM_SEP` separates the role from its content, `IM_END` closes a non-final message, and `FIM_SUFFIX` marks the end of the assistant turn. Generation stops on the assistant end-of-turn marker or a valid stop token. The optional PyTorch dependency is used for training and inference.

## Six-hour temporary GitHub Actions gateway

Open the repository's Actions tab and run **LuqMind Train and Six-Hour Gateway**. Before running it, add a repository Actions secret named `LUQMIND_ADMIN_KEY` with a random value at least 32 characters long.

The workflow:
1. Trains the local transformer from `data/*.txt` and structured JSONL conversations in `data/`.
2. Saves the trained model as a short-retention Actions artifact.
3. Starts the LuqMind API using those local weights.
4. Creates a temporary HTTPS tunnel and writes its gateway URL to the workflow summary.
5. Publishes the monochrome Studio app to GitHub Pages with `gateway.json` containing the temporary URL.
6. Keeps the gateway online for nearly six hours, until the hosted runner ends.

The URL and API-key database are temporary. The gateway stops when the Actions job ends, and keys created during that session are not a permanent hosted account service. Start a new workflow to create a new gateway session. GitHub-hosted runners are temporary CPU machines; they are not persistent production servers.

## Local Qwen partner

LuqMind remains the primary assistant, tool planner, and owner of all tool actions. The optional local Qwen-VL partner is called only when LuqMind produces a malformed tool plan, a response that fails output-quality checks, or an image needs understanding. Qwen does not replace LuqMind's identity, take over tool execution, or silently become the primary model.

The gateway workflow starts Ollama on the same temporary runner and downloads `qwen2.5vl:3b`. Configure a local installation with:

```bash
ollama serve
ollama pull qwen2.5vl:3b
export LUQMIND_QWEN_ENABLED=1
export LUQMIND_QWEN_URL=http://127.0.0.1:11434
export LUQMIND_QWEN_MODEL=qwen2.5vl:3b
```

The Qwen service must be reachable from the LuqMind API process. Qwen2.5-VL requires Ollama 0.7.0 or newer; the 3B model download is about 3.2 GB. In the GitHub Actions gateway this is local to the runner, not local to the visitor's browser or personal computer. The temporary gateway and its Qwen process stop when the Actions job ends. Set `LUQMIND_QWEN_ENABLED=0` to disable the partner. Qwen is not used for every reply; it is a fallback and quality-repair partner.

Uploads support files up to 24 MB. If the LuqMind checkpoint is not loaded, the Studio can still store attachments and show extracted text, but it cannot perform a normal chat analysis until the primary LuqMind model is available. Pixel-level image understanding uses the local Qwen-VL model when it is installed; an external vision endpoint remains an optional fallback.

## Project building, testing and downloads

LuqMind can create standalone HTML pages and games, source files, project folders, and ZIP packages. Generated files are reviewed before they are stored. HTML files can be previewed in Studio and downloaded. ZIP uploads are inspected for unsafe paths, symlinks, corrupt entries and oversized expansion; supported text and source files are extracted as context without executing uploaded code.

The agent can use Docker-backed tools to run Python, Node.js, Rust or Go commands in a network-disabled container with a read-only container filesystem, resource limits, and access only to the current project workspace. Python unit tests run in an isolated Docker image when `LUQMIND_PYTHON_SANDBOX_IMAGE` is configured. Build the image locally with `docker build -f Dockerfile.sandbox -t luqmind-python-sandbox:latest .`, then set `LUQMIND_PYTHON_SANDBOX_IMAGE=luqmind-python-sandbox:latest` before starting the API. The gateway workflows build and configure this image automatically. Browser apps and HTML games can be opened in isolated Chromium through `project_browser_test`; it reports HTTP status, JavaScript errors and failed requests and returns a screenshot that appears in the chat and can be downloaded. Browser tests use `LUQMIND_BROWSER_SANDBOX_IMAGE`, defaulting to `mcr.microsoft.com/playwright/python:v1.51.0-noble`.

3D generation requires a configured external 3D provider. LuqMind validates the provider's OBJ or GLB output, renders a preview in a network-disabled Blender Docker container, and sends that screenshot plus the user's original description to local Qwen-VL for visual comparison. The model is marked approved only when Qwen returns a passing review. A rejected or unavailable review is reported separately; LuqMind must not claim that an unapproved model passed. The Blender image can be configured with `LUQMIND_BLENDER_SANDBOX_IMAGE`, defaulting to `framefactory/blender:4.3.2`. Generated model files, review screenshots and ZIP packages are delivered as authenticated downloads.

## API

All chat endpoints require a generated LuqMind API key in the bearer authorization header. The admin key is only for key management.

- `GET /health`
- `GET /v1/models`
- `POST /v1/chat/completions` — supports streaming and per-request `max_tokens` (capped at 512)
- `POST /v1/uploads` and `GET /v1/uploads/{id}` — image, text/code, PDF, Excel XLSX/XLSM, Word DOCX, PowerPoint PPTX, OBJ, GLB, MTL and safe ZIP uploads with file review
- `POST /v1/files` and `GET /v1/files/{id}` — ZIP packaging and download
- `GET /v1/artifacts/{id}/{filename}` — reviewed source, HTML, image screenshots, PDF, XLSX, OBJ and GLB artifact downloads
- `GET /v1/capabilities` — configured model-provider and agent capabilities
- `POST /v1/vision/analyze` — vision-provider image understanding
- `POST /v1/media/images`, `/v1/media/video`, `/v1/media/audio` — generation-provider adapters
- `POST /v1/3d/generate` — learned 3D provider adapter
- `POST /v1/3d/mesh` — disabled; procedural geometry is not offered
- `POST /v1/roblox/scene` — Roblox scene/importer package
- `GET /v1/roblox/permissions` and `POST /v1/roblox/execute-luau` — operator-granted permission status and isolated Luau execution
- `POST /v1/sandbox/exec` — restricted offline workspace
- `POST /mcp` — MCP JSON-RPC tools
- `GET /v1/keys` — admin only
- `POST /v1/keys` — admin only
- `DELETE /v1/keys/{id}` — admin only

Example non-streaming request:

```bash
curl "$LUQMIND_GATEWAY_URL/v1/chat/completions" \
  -H "Authorization: Bearer $LUQMIND_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}]}'
```

Set `"stream": true` to receive Server-Sent Events with incremental `choices[0].delta.content` chunks, followed by `data: [DONE]`.

## Dashboard

The GitHub Pages developer console is published at:

https://luqmaan1007-collab.github.io/LuqBr/

The Studio reads `gateway.json` from the Pages deployment and automatically fills the temporary gateway URL. Sign in with a username and password (no email verification) or use an API key. The API Manager accepts the admin key for key creation and listing. The chat offers Low, Medium, High and Max response budgets.

The dashboard is static and does not store the admin key or generated app keys in local storage. Live agent activity shows planning stages, code writing, builds, command execution, plugin calls and artifact review without exposing private internal reasoning. Do not expose the admin key in app clients, source code, or public logs. A temporary tunnel URL is publicly reachable; API routes are protected by bearer keys.

## Model limitations

The default training dimensions are 3 transformer layers, 8 attention heads and width 512, targeting approximately 10 million parameters with the current 261-token byte-level vocabulary. The actual count is written to checkpoint metadata; changing dimensions changes the count. Training examples are grouped into chat, coding, mathematics, Roblox, 3D polygon modeling, design, animation, typography, sound design and multilingual domains. The model still needs a much larger, carefully licensed and quality-filtered corpus, held-out evaluation sets, instruction tuning, and preference evaluation before it can compete with leading systems. Image uploads are stored and may provide OCR text. Pixel-level image understanding can use local Qwen-VL when Ollama is running or an optional external vision endpoint configured with `LUQMIND_VISION_URL`, `LUQMIND_VISION_API_KEY`, and `LUQMIND_VISION_MODEL`; upload storage alone does not provide image understanding. PDF and Excel uploads are parsed into bounded text context and checked before use. Source files are reviewed for supported syntax, and OBJ/GLB assets are checked before delivery. The optional LoRA fine-tuning command trains low-rank adapters against an existing checkpoint and merges them into a standard inference checkpoint: `python -m luqmind.lora_finetune --base-dir artifacts/luqmind --data-dir data --output-dir artifacts/luqmind-lora --steps 500`. Install the training extra first. PDF and XLSX files can be created through the document generator. Procedural mesh generation is disabled. The learned mesh generator requires a trained checkpoint; the current starter OBJ corpus contains procedural fixtures, so it is not evidence of high-quality real-world 3D understanding. Generated OBJ and GLB files are structurally checked and visually reviewed by Qwen-VL using a Blender Docker render. Browser screenshots are captured by the isolated Playwright Docker runner. Roblox packages include a Luau Studio importer but do not remotely operate Roblox Studio. Image, video and audio synthesis require separate generation models and are not currently bundled. It can learn patterns in the small included corpus, but it is not comparable to a modern general-purpose assistant. The 4T-parameter configuration is a capacity specification, not an allocated or trained model. A 4T model and 2T-token training run require large-scale distributed compute, memory, storage, energy, data governance, and a substantially larger training system.

LuqMind's primary model is trained from scratch. The optional Qwen partner is a separately pretrained local model used only as a fallback helper; it does not replace LuqMind. The temporary HTTPS tunnel is networking infrastructure, not an AI model. PhotonCore currently includes a NumPy optical-compute simulator and a hardware interface contract; no photonic hardware is connected or fabricated. The simulator is not a CPU/GPU-free production accelerator.

## Tests

```bash
python -m pip install .
python -m unittest discover -s tests -v
```


## Local 3D and animation generation

- Store the existing 3D ONNX model in `~/.luqmind/models/3d/`; the runtime discovers it automatically. If multiple models exist, include `3d` in the intended filename.
- Install `pip install '.[onnx3d]'` for ONNX Runtime and point-cloud mesh support. No external 3D generation API is required by the 3D tool.
- The `animation_generate` tool creates an animated GLB, MP4 preview, PNG review frame and editable BLEND project in isolated Blender Docker.
- Every MCP tool result receives a private Qwen audit. Qwen-VL additionally reviews images, sampled MP4 frames and WAV spectrograms when FFmpeg is installed. WAV review includes structural checks and spectrogram inspection, not direct audio listening.
- Every generated project source file receives its own authenticated download URL; generated media, model exports, editable Blender projects and ZIP packages are downloadable too. Individual artifacts up to 80 MB are supported.

See `THREE_D_MODEL_AND_STUDIO_BRIDGE.md` for the model input/output contract and setup details.

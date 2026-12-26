# LuqBot artifact, plugin and MCP pipeline

## Artifact review and delivery

Every workspace source write is checked before it is written. The agent can also call the dedicated `code_review`, `file_review` and `3d_model_review` tools. PDF, XLSX, DOCX and PPTX uploads are extracted for chat context and checked for container integrity. ZIP packages are checked before they are returned.

Supported generated outputs include reviewed text/source files, HTML, CSV, JSON, YAML, PDF, XLSX, DOCX, PPTX, ZIP, OBJ, GLB and reviewed base64 binary artifacts. Unknown binary formats are marked with a validation warning rather than falsely claiming format-specific integrity. HTML files are delivered with an isolated preview and a separate download action. Text artifacts are limited to 1 MB; binary artifacts are limited to 8 MB.

Installer and executable outputs are blocked, including APK, AAB, EXE, DMG, APP, AppImage, ISO, IPA, MSI, PKG, DEB, RPM and MSIX/AppX. AI checkpoint formats are blocked, including PT, PTH, CKPT, safetensors, ONNX, GGUF, TFLite and MLModel. This is a safe artifact generator, not a package builder or model-training service.

## Real 3D generation

Procedural mesh generation and the experimental byte-level mesh checkpoint are disabled. Configure an external provider using:

- `LUQMIND_THREE_D_URL`
- `LUQMIND_THREE_D_API_KEY`
- `LUQMIND_THREE_D_MODEL`

The configured endpoint is called with a JSON prompt request and must return OBJ UTF-8 text or GLB base64 in the response (for example `obj`, `obj_text`, `glb_base64`, or a `data[]` item containing those fields). URL-only responses are not downloaded. LuqBot reviews the geometry/binary structure before publishing direct files and a ZIP. A missing provider or invalid output fails explicitly; no procedural fallback is generated.

## Preinstalled MCP connectors

The Plugins view includes GitHub MCP, Blender MCP and Custom MCP. Connect each to its actual HTTPS MCP endpoint and supply its access token when required. LuqBot negotiates MCP protocol versions 2025-03-26 and 2024-11-05, sends the initialized notification, discovers paginated tools, and forwards tool calls. MCP tool errors are surfaced to the agent instead of being reported as success.

For headless deployments, configure any of these environment pairs before starting the gateway:

- `LUQMIND_GITHUB_MCP_URL` / `LUQMIND_GITHUB_MCP_TOKEN`
- `LUQMIND_BLENDER_MCP_URL` / `LUQMIND_BLENDER_MCP_TOKEN`
- `LUQMIND_CUSTOM_MCP_URL` / `LUQMIND_CUSTOM_MCP_TOKEN`

A connector still needs a reachable server and valid credentials; installing the connector entry does not provision GitHub or Blender hosting. Connected MCP tools are made available to the chat agent. The agent may import a generated OBJ/GLB only when a connected tool explicitly supports that operation and confirms success.

## Live agent progress and questions

The agent emits live stage and tool events for planning, code writing, building, command execution, plugin/MCP calls, validation and final review. These are action statuses, not private internal reasoning. A clarification is shown as a question in the chat. The user can answer normally or press **× Skip question**; skipping sends the instruction to continue with sensible defaults.

## Code benchmark

Run the manual GitHub Actions workflow **LuqBot Code Frontier Benchmark**. It evaluates ten deterministic Python coding tasks against the configured chat provider and fails below the default 60% pass rate. This is an internal lightweight benchmark, not an official SWE-bench/HumanEval score. A 60% target is a gate, not a claimed result; the workflow must be run to measure it.

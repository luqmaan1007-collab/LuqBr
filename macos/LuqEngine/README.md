# Lino

Lino is an experimental native macOS game editor and shared C++20 runtime. The desktop editor provides project creation and opening, ZIP import, a scene hierarchy, procedural primitive creation, asset importing, source editing, scene preview, background builds, export controls and an MCP setup panel.

## Projects

Every Lino project has a root `project.lino` JSON package manifest. It contains the project format/version, display name, stable reverse-DNS package identifier, package version, engine name and entry scene. New projects are created with this file. The macOS application registers the `.lino` extension so opening a `project.lino` file launches Lino and opens its containing project. ZIP import extracts a project and searches for its `project.lino` manifest.

## Editor and languages

- Scene hierarchy with cameras, lights, characters, triggers and editable built-in cube, sphere, cylinder, cone, torus and capsule meshes.
- Basic scene viewport and keyboard-controlled character preview.
- Position, rotation and scale inspector fields with a basic drag move gizmo.
- Source editor for C++ (`.cpp`, `.h`, `.hpp`) and C# (`.cs`, `.csproj`) source.
- C++ projects build through CMake with C++20; C# projects build through the installed .NET SDK.
- Source editing is a lightweight text editor. Integrated language servers, syntax-aware refactoring, breakpoints and a debugger are not implemented.
- Help tab describes project, scene, source and export workflows.

Lino Studio supports vertex selection and movement, face selection, triangular face extrusion, inset and bevel, triangle subdivision, dominant-axis planar UV generation, live normal recalculation, OBJ export and limited single-file OBJ/glTF/GLB/IQM import. UV seam editing, island packing, retopology, sculpting, material texture graphs and full multi-file glTF asset packaging remain unfinished.

## Rendering and simulation

- Metal PBR prototype with Cook-Torrance/GGX, metallic/roughness shading, directional shadow-map pass and analytic environment approximation.
- CPU cloth stretch/bend solver, pinning, wind, normals, wrinkle-energy measurement, spatial-hash self-collision, sphere/capsule and triangle-mesh collision.
- Shared C++20 runtime and skeletal animation sampling.
- Metal compute prototype; Vulkan and Direct3D 12 backend interfaces are currently unavailable placeholders.
- Full HDR image-based lighting, screen-space reflections, bloom, post-processing graph, production Vulkan/D3D12 graphics renderers, production frame graph and complete animation asset binding remain unfinished.

## Claude and MCP

The Claude Code plugin sources are in `ClaudePlugin/`; the build workflow packages them as `Lino-Claude-Plugin.zip`. Install the plugin with Claude Code's local plugin directory option, then run its `install.sh` against the Lino repository. The installer builds the MCP server and scopes it to the repository through `LUQENGINE_WORKSPACE`.

The MCP server exposes project inspection, file read/write/patch, scene and cloth creation, game scaffolding and allowlisted build/test tasks. It can modify the full Lino repository when the repository root is its configured workspace. It does not grant unrestricted access to the rest of the computer.

## Build and export

Use Build or Export in the editor; tasks run in the background and report compiler output in Output.

- macOS DMG: packages the native Lino editor. The workflow builds and uploads the app and DMG.
- Windows EXE: the workflow builds the Lino native C++ runtime executable on Windows and uploads it. Game-project EXE export requires a Windows toolchain or MinGW cross-compiler and an executable CMake target.
- Android APK: builds a compatible Gradle Android project using its debug target without release signing credentials.
- iOS IPA: requires Xcode, an Apple Developer Team ID, a signing identity, an ExportOptions.plist and credentials/certificates configured in Xcode. Lino prompts for the project signing settings but does not store an Apple ID password.

The exporters are platform project adapters, not a finished single-project cross-platform runtime. The shared runtime still needs complete platform window/input/audio, production rendering backends, integrated scene loading/execution, full glTF/GLB asset pipelines, advanced collision shapes and gameplay systems, plus platform application shells before one Lino game can be exported unchanged to every platform.

Lino is an early-stage engine foundation, not a finished AAA engine. A commercial-quality AAA engine requires substantially more implementation, profiling, content tools, testing and platform certification.


## Cross-platform editor

The `Studio/` target is a native C++ desktop editor built with raylib. It provides a real-time 3D viewport, hierarchy, primitive mesh creation, transforms, material color editing, scene save/load and OBJ export. GitHub Actions builds Windows, macOS and Linux editor binaries independently of the SwiftUI macOS editor. The Windows artifact is `LinoStudio.exe`, a desktop editor rather than the command-line runtime executable.


## Physics runtime

The shared C++ runtime now includes a deterministic CPU rigid-body foundation with gravity, accumulated forces, sphere and axis-aligned box colliders, static planes, sphere/box and box/box contacts, restitution, friction, sphere-to-sphere contacts and configurable solver substeps. Runtime tests cover resting contact, sphere separation, body lookup and removal. This is a starter physics layer, not a replacement for a mature production physics engine.


## AI Assistant packages and creator formats

Open AI Assistant in the editor to prepare a Claude Desktop `.mcpb` bundle or ChatGPT Desktop / Codex MCP ZIP for the selected project. See `Integrations/AI_ASSISTANT.md`. The project and creator package formats are specified in `CREATOR_PACKAGES.md`: starter projects are ZIP archives named with the `.lino` extension; plugin ZIPs support JavaScript, JSON, C and C++; 3D asset ZIPs support glTF and GLB.

The current MCP integration remains project-workspace scoped. When C++ Studio is open on the same project, MCP scene-object tools update `Scenes/Main.luqscene` and Studio reloads those changes into the active scene and viewport. This is file-backed synchronization; direct in-memory gizmo, mesh-editing, animation and playback control are not yet exposed. A production global marketplace registry and publishing service are not yet connected.

## Stability status

Project and scene formats are versioned. Version 1 is the only supported explicit schema at this stage; legacy versionless Lino projects/scenes remain readable as version 1. Explicit unsupported versions are rejected rather than silently interpreted. The SwiftUI editor keeps a bounded diagnostic log at `~/Library/Application Support/Lino/Logs/editor.log`. This is an action/build log, not a native crash dump. Lino Studio uses protected temporary-file replacement for scene and imported-asset manifest writes. The macOS, Windows and Linux build workflows run the Studio format regression tests, and the macOS packaging build runs both runtime and Studio CTest suites.

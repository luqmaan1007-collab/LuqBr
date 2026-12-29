# LuqEngine

LuqEngine is an experimental native macOS game editor and shared C++20 runtime. The desktop editor provides project creation/opening, a scene hierarchy, asset importing, source editing, a Metal PBR viewport, build output, export controls and an MCP setup panel.

## Desktop workflow

Open LuqEngine, choose New or Open, edit project source and scene files, import assets, build, and export from the editor. Build and export processes run in the background and report their output in the Output panel; users do not need to operate Terminal for the editor workflow.

New projects include a LuqEngine project descriptor, starter scene, sample C++ player-controller source, CMake build target, game-design brief, asset folder and licence register.

The editor now persists selected-object position, rotation and scale to the main scene file and provides a basic draggable X/Y move gizmo. A SceneKit project-scene preview loads primitive scene objects, lights, transforms and the starter character. Play mode supports keyboard movement and jumping for the primitive character. This is an early playable preview, not yet a full scripting/physics runtime; imported mesh rendering, camera rig controls, undo/redo and full transform gizmos remain unfinished.

## Rendering and simulation

- Metal forward PBR prototype with Cook-Torrance/GGX, metallic/roughness shading, directional shadow-map pass and analytic environment approximation.
- CPU cloth stretch/bend solver, pinning, wind, normals, wrinkle-energy measurement, spatial-hash self-collision, sphere/capsule and triangle-mesh collision.
- Shared C++20 runtime and skeletal animation sampling.
- GPU compute backend work is experimental; GPU skinning and cloth collision dispatches are not yet automatically bound to imported character meshes.
- Full HDR image-based lighting, screen-space reflections, bloom, a post-processing graph, production Vulkan/D3D12 graphics renderers and a production frame graph remain future work.

## MCP AI coding

The AI/MCP panel displays a workspace-specific MCP configuration and lets you copy it. The bundled MCP server exposes project inspection, file read/write/patch, scene and cloth creation, game scaffolding and allowlisted build/test tasks. Connect it to ChatGPT or Claude; the external assistant can then iteratively create and modify scripts, scenes, gameplay logic and project data. LuqEngine does not embed a private ChatGPT/Claude model or bypass the assistant provider's own MCP connection flow.

## Export support

- DMG packages the running LuqEngine macOS app.
- APK builds an Android Gradle project containing its own Android application/runtime.
- IPA archives an iOS Xcode project and requires Apple signing/provisioning.
- EXE builds a CMake project using a Windows-capable toolchain.

The current exporters are platform project adapters, not a finished single-project cross-platform game runtime. The shared runtime still needs platform window/input/audio, production rendering backends, scene loading/execution, glTF/GLB import, physics/gameplay systems and platform application shells before one LuqEngine game can be exported unchanged to every platform.

LuqEngine is early-stage software, not yet a commercial AAA engine. This README describes the implemented editor foundation and remaining engineering work.

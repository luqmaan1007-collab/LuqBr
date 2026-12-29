# LuqEngine

LuqEngine is an experimental native macOS editor and shared C++20 runtime project. This milestone adds a forward PBR Metal viewport prototype, triangle-mesh cloth collision and workspace-scoped MCP game coding tools.

## PBR viewport

- Cook-Torrance forward shading with GGX distribution, Schlick Fresnel, metallic/roughness controls and depth testing.
- Directional key light, analytic environment reflection/ambient approximation and tone mapping.
- This is not yet a full AAA renderer: shadow-map rendering, HDR image-based lighting, screen-space reflections, bloom and a configurable post-processing graph remain outstanding.

## Shared runtime

- Portable C++20 library with CMake tests.
- CPU cloth stretch/bend solver, pinning, wind, normals and wrinkle-energy measurement.
- Spatial-hash cloth self-collision.
- Sphere, capsule and triangle-mesh cloth collision.
- Skeletal hierarchy and animation sampling into final skin matrices.
- Native Metal compute integration backend with buffer upload/readback and cloth integration dispatch.
- Metal/Vulkan shader source prototypes for cloth collision and skinning; GPU skinning and GPU collision dispatch are not yet connected to character meshes.
- Vulkan and Direct3D12 are not implemented backends in this revision.

## MCP game coding agent

The MCP server exposes workspace-scoped tools for listing, reading, writing and precisely patching project files; creating scenes and cloth configs; scaffolding a game project; and running allowlisted CMake, CTest, Swift and Godot checks. File access is constrained to the configured workspace, writes are atomic and limited to 2 MB, and arbitrary shell commands are not exposed.

Build the editor and MCP server:

\`\`\`sh
cd macos/LuqEngine
swift build -c release
\`\`\`

The executable is .build/release/luqengine-mcp. Set its working directory to the game project, or set LUQENGINE_WORKSPACE explicitly. An AI coding assistant can use the tools to create and modify scripts, scenes, gameplay systems, UI and project assets metadata, then run supported validation tasks and fix errors. The MCP toolset enables iterative whole-game development; it does not make the unfinished runtime automatically execute every generated component.

## Build the shared runtime

\`\`\`sh
cd macos/LuqEngine/Runtime
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
ctest --test-dir build --output-on-failure
\`\`\`

GitHub Actions compiles the editor/MCP app and tests the portable C++ runtime on macOS, Windows and Linux. Platform compilation does not prove complete playable runtime support.

## Export status

DMG packages the native macOS editor. APK builds a supplied Android Gradle project. IPA archives a supplied iOS Xcode project and requires Apple signing/provisioning. EXE builds a supplied CMake project with a Windows-capable toolchain. These adapters do not yet export one LuqEngine game project to all four platforms. A unified glTF/GLB asset pipeline, platform window/input/audio layers, production graphics backends, scene execution, physics integration and platform app shells remain required.

LuqEngine is early-stage software, not a finished AAA engine. The renderer and MCP agent are foundations for building toward that goal.

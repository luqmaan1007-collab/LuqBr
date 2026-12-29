# LuqEngine

LuqEngine is an experimental lightweight native macOS 3D engine foundation built with Swift, SwiftUI and Metal.

## Current foundation

- Native macOS editor shell with scene and asset panels.
- Metal-backed animated 3D preview.
- MCP server over stdio with scene creation, cloth setup configuration and project inspection tools.
- Position-based cloth simulation module with Verlet integration, stretch/bend constraints, pinning, gravity, wind and floor collision.
- Wrinkle/strain energy metric for material and wrinkle pipeline experimentation.
- Export command-line entry points for DMG, APK, IPA and EXE game projects.
- GitHub Actions macOS build and app artifact packaging.

## Build the editor and MCP server

```sh
cd macos/LuqEngine
swift build -c release
swift run -c release LuqEngine
```

## Export targets

```sh
./scripts/export.sh dmg
./scripts/export.sh apk /path/to/android-gradle-project
./scripts/export.sh ipa /path/to/ios-xcode-project
./scripts/export.sh exe /path/to/windows-cmake-project
```

- **DMG:** packages the native macOS editor app using Apple's `hdiutil`.
- **APK:** builds a supplied Android Gradle project with its release task. Android SDK and signing configuration must be installed/configured.
- **IPA:** archives a supplied iOS Xcode project and exports using its `ExportOptions.plist`. Apple signing certificates and provisioning profiles are required.
- **EXE:** configures and builds a supplied CMake project for Windows. A Windows-capable compiler/toolchain is required. Unsigned cross-build output must be tested on Windows.

Important: the current Swift/Metal editor is macOS-only. The APK, IPA and EXE export adapters build compatible game projects supplied for those targets; they do not yet port the Swift/Metal editor or automatically translate one game build to every platform. A shared cross-platform runtime is a planned engine milestone.

## Cloth simulation

`Sources/LuqEngineApp/ClothSimulation.swift` provides a CPU position-based dynamics prototype. It is an initial simulation core, not yet GPU accelerated and not yet integrated as a rendered mesh in the viewport. It includes configurable grid resolution, Verlet motion, stretch and bend constraints, pinned top edge, gravity, wind and floor collision.

## AI integrations

See [ChatGPT MCP setup](Integrations/CHATGPT.md) and [Claude Desktop setup](Integrations/CLAUDE.md). The MCP server uses local stdio JSON-RPC. Use the absolute executable path and set the working directory to the project being edited.

## Requirements

- macOS 13 or later for the editor
- Swift 5.9+ and Xcode Command Line Tools
- Android SDK/Gradle for APK exports
- Xcode and Apple signing assets for IPA exports
- CMake plus a Windows toolchain for EXE exports

LuqEngine is an early engine foundation, not yet a complete AAA engine. Production PBR, global illumination, skeletal animation, GPU cloth, collision-grade self-collision, audio, physics, asset importers, profiling and shared cross-platform runtime remain future work.

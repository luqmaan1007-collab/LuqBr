# LuqEngine

LuqEngine is an experimental lightweight native macOS editor with a new shared C++20 runtime foundation targeting macOS, iOS, Android and Windows.

## Editor and AI foundation

- SwiftUI editor shell and Metal viewport prototype.
- MCP server over stdio with scene creation, cloth setup configuration and project inspection tools.
- ChatGPT and Claude MCP setup guides in `Integrations/`.

## Shared runtime foundation

See [Runtime/README.md](Runtime/README.md).

- Portable C++20 library with CMake and cross-platform build tests.
- Shared scene/render-device contracts, PBR material data and light data.
- Cloth CPU reference solver with stretch/bend constraints, pinning, wind, normals and wrinkle-energy measurement.
- Metal compute shader starting points for cloth integration and four-influence skeletal skinning.
- Vulkan compute shader starting points for cloth integration and skeletal skinning.
- Skeleton hierarchy and animation clip/track data structures with animator timing interface.
- Metal PBR fragment shader starting point.

These are engine foundations, not a finished AAA renderer. The compute shaders are not yet dispatched by a production GPU backend. The current animator does not yet evaluate animation tracks into final joint matrices. The current cloth GPU shader is an integration pass; GPU constraint iterations, self-collision, character collision and runtime mesh synchronization remain to be implemented.

## Build the macOS editor and MCP server

```sh
cd macos/LuqEngine
swift build -c release
swift run -c release LuqEngine
```

## Build the shared runtime

```sh
cd macos/LuqEngine/Runtime
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
ctest --test-dir build --output-on-failure
```

GitHub Actions builds and tests the shared C++ library on macOS, Windows and Linux, cross-compiles Android arm64 and builds an iOS simulator library. This verifies the shared core compiles; it does not yet produce complete playable game packages for all platforms.

## Export adapters

```sh
./scripts/export.sh dmg
./scripts/export.sh apk /path/to/android-gradle-project
./scripts/export.sh ipa /path/to/ios-xcode-project
./scripts/export.sh exe /path/to/windows-cmake-project
```

- **DMG:** packages the native macOS editor.
- **APK:** builds a supplied Android Gradle project.
- **IPA:** archives a supplied iOS Xcode project; Apple signing and provisioning are required.
- **EXE:** builds a supplied CMake project with a Windows-capable toolchain.

The APK, IPA and EXE adapters package compatible supplied projects. They do not yet package a LuqEngine game from a single shared game project. A unified asset pipeline, platform input/audio/window layers, production Metal/Vulkan/D3D12 render backends, animation evaluation, physics integration and platform app shells are still required for true one-project exports.

## Cloth prototype

`Sources/LuqEngineApp/ClothSimulation.swift` is the earlier Swift CPU prototype. `Runtime/src/Cloth.cpp` is the shared C++ CPU reference solver. Metal and Vulkan shader source is in `Runtime/shaders/`.

## Requirements

- macOS 13+, Swift 5.9+ and Xcode Command Line Tools for the editor.
- CMake 3.24+ and a C++20 compiler for the shared runtime.
- Android SDK/NDK for Android cross-compilation and Gradle for APK packaging.
- Xcode and Apple signing assets for IPA packaging.

LuqEngine remains an early-stage engine project. It is not yet a commercial AAA engine, and its cross-platform runtime is currently a compile-tested foundation rather than a complete cross-platform game runtime.

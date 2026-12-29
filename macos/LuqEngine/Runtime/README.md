# LuqEngine Shared Runtime

This directory is the beginning of a shared C++20 runtime intended to be consumed by native front ends on macOS, iOS, Android and Windows. The goal is one scene, animation, physics and asset pipeline with platform-specific rendering and packaging layers.

## Current implementation

- Portable C++20 runtime library and CMake build.
- PBR material and light data contracts.
- Cloth particle/constraint simulation with stretch and bend constraints, pinned edges, wind, normals and wrinkle-energy measurement. The current C++ solver is a CPU reference implementation.
- Metal compute kernels for cloth integration and four-weight skeletal vertex skinning.
- Vulkan GLSL compute kernels for cloth integration and skeletal vertex skinning.
- Skeleton hierarchy data model, animation clip/track data model and animator timing interface.
- Runtime render-device abstraction for platform backends.

## Build and test

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
ctest --test-dir build --output-on-failure
```

## Target strategy

| Target | Graphics backend | Packaging |
| --- | --- | --- |
| macOS | Metal | .app / .dmg |
| iOS | Metal | .app archive / .ipa |
| Android | Vulkan, with GLES fallback planned | .so / .apk |
| Windows | Direct3D 12 or Vulkan | .dll / .exe |

The shared C++ runtime is designed to compile on all four target families. Rendering backends, platform input/audio/window adapters, asset import, and app packaging still need to be implemented and integrated before this is a complete one-click cross-platform game engine. The Metal and Vulkan shader files are shader starting points; they are not yet dispatched by a production render backend.

## Character asset pipeline

Use glTF 2.0 / GLB as the interchange format for skinned characters, PBR materials, skeletons and animation clips. Keep vertex influences to four joints for the current GPU skinning kernels. High-quality character appearance also requires authored or licensed meshes, normal/roughness maps, physically based lighting, tone mapping, environment probes, shadows and animation retargeting. The shader snippets here are not a complete AAA character renderer.

## GPU cloth roadmap

The Metal and Vulkan compute kernels provide the first GPU integration pass. A complete GPU cloth pipeline must add constraint solving, self-collision, collision against animated characters, tearing controls, stable substeps, buffer synchronization and renderer integration. The current CPU solver is the deterministic fallback and test reference.

# LuqEngine Shared Runtime

This directory contains the shared C++20 runtime foundation for native front ends on macOS, iOS, Android and Windows.

## Implemented in this milestone

- Portable C++20 runtime and CMake test target.
- PBR material and light data contracts.
- CPU cloth reference solver with stretch and bend constraints, pinned edges, wind, normals and wrinkle-energy measurement.
- Cloth collision against moving sphere and capsule colliders. Supply capsules/spheres each frame from the animated character rig to approximate body collision.
- Cloth self-collision using a spatial hash broad phase and local particle separation. Immediate mesh-neighbor pairs are excluded to avoid fighting structural constraints.
- Metal and Vulkan compute shader sources for particle integration and sphere collision.
- GPU skinning shader sources for Metal and Vulkan.
- Skeletal hierarchy and animation sampling data structures.
- A graphics backend contract for buffer allocation, uploads, readback and cloth compute dispatch.

## Build and test

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
ctest --test-dir build --output-on-failure
```

## Backend status

| Target | Intended API | Current state |
| --- | --- | --- |
| macOS / iOS | Metal | Shader kernels and backend contract; native device/command-queue/pipeline implementation still required |
| Android / Linux | Vulkan | GLSL kernels and backend contract; Vulkan device/swapchain/pipeline implementation still required |
| Windows | Direct3D 12 | Backend contract only; D3D12 device, descriptor, command-list and pipeline implementation still required |

The API contract is not itself a production renderer. The current CMake build does not claim that these GPU shaders are compiled or dispatched by a production backend. The platform adapters must implement GraphicsBackend and connect to the editor viewport before GPU rendering can be called complete.

## Cloth and characters

Character rigs should export animated collision capsules/spheres each frame. The CPU solver supports those colliders and a spatial-hash self-collision pass. The current collision pass is a stable baseline, not a finished production cloth system: it does not yet support triangle-mesh collision, continuous collision detection, tearing, friction, or a GPU self-collision broad phase.

Use glTF 2.0 / GLB for skinned characters, PBR materials, skeletons and animation clips. High-quality character rendering also requires authored or licensed meshes, normal/roughness maps, physically based lighting, tone mapping, environment probes, shadows, animation retargeting and platform GPU backends.

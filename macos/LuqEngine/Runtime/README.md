# LuqEngine Shared Runtime

Portable C++20 runtime foundations for native front ends on macOS, iOS, Android and Windows.

## Implemented

- PBR material and light data contracts.
- CPU cloth solver with stretch/bend constraints, pinning, wind, normals and wrinkle-energy measurement.
- Spatial-hash cloth self-collision.
- Cloth collision against spheres, capsules and triangle meshes using closest-point projection.
- Skeleton hierarchy and animation sampling into final skin matrices.
- Metal compute backend with native device, command queue, buffer upload/readback, cloth integration, four-influence GPU skinning dispatch, GPU cloth self-collision and GPU triangle-mesh collision dispatch.
- Metal/Vulkan shader source prototypes for particle integration, sphere collision and four-influence skinning.

## Build

\`\`\`sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
ctest --test-dir build --output-on-failure
\`\`\`

## Backend status

| Target | Current state |
| --- | --- |
| macOS / iOS | Metal compute integration backend exists; editor has a separate PBR forward viewport prototype. No full scene renderer or automatic character-mesh binding yet; compute skinning and cloth collision dispatches are exposed through the backend API. |
| Android / Linux | Vulkan shader prototypes only; no Vulkan device, compute dispatch or presentation backend in this revision. |
| Windows | No Direct3D 12 backend in this revision. |

## Outstanding

GPU skeletal skinning dispatch and character-mesh binding; GPU cloth self-collision and GPU triangle collision; shadow maps; HDR environment probes; screen-space reflections; post-processing graph; glTF/GLB import; texture/material streaming; swapchain presentation; resource lifetime management; unified cross-platform game host.

The CPU collision implementation is a reference baseline, not a production solver. It does not include continuous collision detection, friction or tearing. Character rigs can provide moving sphere/capsule colliders each frame, while triangle colliders can be supplied from static or updated collision meshes.

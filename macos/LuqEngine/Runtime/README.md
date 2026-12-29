# LuqEngine Shared Runtime

The C++20 runtime now has a native Metal cloth-compute backend and an optional native Vulkan cloth-compute backend.

## Metal
On Apple platforms the backend creates an MTLDevice and command queue, compiles the cloth integration kernel, allocates shared GPU buffers, uploads and reads back particle data, and dispatches the compute pipeline.

## Vulkan
When CMake finds both the Vulkan SDK and glslc, it compiles the GLSL cloth kernel to SPIR-V. The backend creates a Vulkan instance, selects a compute queue, creates a device, allocates host-visible storage buffers, builds a compute pipeline and descriptor set, and dispatches the cloth integration kernel. Without those SDK components, the factory returns unavailable.

## Direct3D 12
A native D3D12 backend is not implemented yet; the factory remains unavailable rather than falsely reporting a working device.

## Scope
These are compute backends, not finished game renderers. Swapchain presentation, render passes, PBR material binding, GPU skinning dispatch, shadows, post-processing, frame graph, asset streaming and editor viewport integration remain outstanding. CPU cloth supports sphere/capsule character colliders and spatial-hash self-collision; GPU self-collision and triangle-mesh collision remain outstanding.

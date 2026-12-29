# LuqEngine Shared Runtime

The C++20 runtime provides native compute backends for cloth particle integration.

- Metal: native MTLDevice, command queue, compiled compute pipeline, shared GPU buffers, uploads/readback and dispatch.
- Vulkan: optional native instance/device/compute queue, host-visible storage buffers, SPIR-V compute pipeline and dispatch when Vulkan SDK and glslc are available.
- Direct3D 12: native device, compute queue, root signature, HLSL compute pipeline, UAV buffers, upload/readback staging and dispatch on Windows.

These are compute backends, not finished game renderers. Swapchain presentation, render passes, PBR material binding, GPU skinning dispatch, shadows, post-processing, frame graph, asset streaming and editor viewport integration remain outstanding. CPU cloth supports sphere/capsule character colliders and spatial-hash self-collision; GPU self-collision and triangle-mesh collision remain outstanding.

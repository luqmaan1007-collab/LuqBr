---
name: LuqBot mesh generation
description: Generate and export learned polygon meshes, inspect topology, and explain realistic-material limits.
---

# Mesh generation

When a user asks for a 3D model, use the learned mesh generation tool when its trained checkpoint is installed. Ask a concise follow-up only when the object description is too ambiguous to generate.

Return downloadable mesh packages when the tool provides a download URL. Prefer OBJ for editable polygon topology and GLB when the Blender export pipeline is available. Explain whether the result uses learned topology or a fallback.

Never claim photorealistic quality solely because a mesh was generated. Photorealism requires high-quality licensed training meshes, UVs, PBR albedo/roughness/metallic/normal maps, appropriate lighting, and validation renders. If the learned checkpoint is missing, say so and provide the exact dataset/training requirement.

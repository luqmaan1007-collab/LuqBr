# LuqBot PBR mesh training dataset

Put licensed, redistributable assets under this directory. Each asset must include an OBJ file, its referenced MTL file, and every referenced texture image.

The trainer validates polygon geometry (at least 16 vertices and 8 faces), UV coordinates (vt), vertex normals (vn), MTL materials and texture image references. It records whether albedo, roughness, metallic and normal maps are present.

Keep each asset's OBJ, MTL and textures together, using relative paths within that asset folder. Do not reference files outside the asset folder.

Run:

    python -m pip install -e '.[train]'
    python LuqMind/training/train_pbr.py --data LuqMind/training/mesh_dataset --output artifacts/luqbot-pbr --steps 4000

The current PBR trainer learns geometry and material-reference text. It checks that texture images exist but does not yet learn image pixels or synthesize texture maps. It does not establish photorealism. An image encoder/decoder and render-based evaluation are still required.

# LuqMind geometry training

LuqMind keeps language learning and 3D geometry learning separate.

The language pipeline uses multilingual Wikipedia extracts to create chat-format examples about grammar, syntax, language and linguistics. Wikipedia is text knowledge; it is not a source of mesh vertex and face data.

The experimental geometry pipeline is:

```bash
mkdir -p data/meshes
python -m luqmind.mesh_learning --data-dir data/meshes --output-dir artifacts/mesh-model --steps 500
```

The gateway can now fetch a small Objaverse sample automatically. It checks each object's metadata and downloads only CC0, CC-BY and CC-BY-SA assets, converts their GLB files to OBJ, and writes `data/meshes/objaverse-attribution.json`. The dataset script can also be run manually: `python -m luqmind.mesh_dataset --output-dir data/meshes --limit 24 --candidate-pool 10000`. You can still add other properly licensed Wavefront OBJ meshes manually. The trainer normalizes vertex point clouds and trains a PointNet-style autoencoder with symmetric Chamfer reconstruction loss. It currently learns point distributions only. It does not generate production meshes and does not learn face topology, UV maps, PBR materials, textures or photorealistic rendering.

Objaverse is one possible research dataset. It contains hundreds of thousands of 3D assets, but individual asset licenses differ. Check the metadata for every downloaded object and retain attribution; do not assume every item permits commercial use. Convert selected, license-compatible assets to OBJ before training.

A successful training run only proves that the geometry encoder optimized on the supplied mesh corpus. It is not evidence that LuqMind can generate valid new 3D assets. Generation remains behind the separate reviewed 3D-provider workflow until a generative mesh model is trained and independently evaluated.

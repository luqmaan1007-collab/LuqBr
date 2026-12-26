# LuqBot mesh training dataset

Place licensed Wavefront OBJ assets in this directory before starting the mesh-training workflow. The first training stage requires at least eight OBJ files, each containing at least 16 vertex records and 8 polygon records.

Use high-quality, varied meshes with clean vertex and face topology. Keep source attribution and license records alongside the assets. You may add a same-named `.txt` sidecar for each OBJ (for example `car.obj` plus `car.txt`) with a short object description; the text becomes a weak prompt label during training. Do not upload models unless their licenses permit model training and redistribution of the resulting checkpoint.

The training job reads only OBJ vertex and face records. It does not yet learn UV coordinates, image textures, rigging, animation or semantic text-to-3D alignment. Those are later model stages required for reliable photorealistic output.

Start the workflow from GitHub Actions: LuqBot model training. Set the mesh dataset path to this directory. The resulting `luqbot-learned-mesh-checkpoint` artifact contains the model weights and training metadata.


## Included starter meshes

This repository includes eight procedurally generated OBJ examples: sphere, cylinder, cone, torus, beveled box, pyramid, capsule and ellipsoid. They are original synthetic geometry fixtures, not scanned or photorealistic assets. They make the training pipeline runnable and teach basic OBJ syntax and primitive topology; they are not enough to establish strong semantic text-to-3D generation. Add diverse, properly licensed detailed assets for meaningful model quality improvements.

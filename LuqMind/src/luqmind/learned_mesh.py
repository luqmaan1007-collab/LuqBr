from .onnx_3d import generate_learned_mesh


def generate_mesh_from_local_model(prompt):
    return generate_learned_mesh(prompt)

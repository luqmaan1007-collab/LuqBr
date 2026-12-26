def generate_learned_mesh(prompt, output_dir="artifacts/learned-3d"):
    raise RuntimeError(
        "The experimental byte-level mesh checkpoint is not a semantic 3D generator and is disabled. "
        "Configure LUQMIND_THREE_D_URL, LUQMIND_THREE_D_API_KEY and LUQMIND_THREE_D_MODEL "
        "to use the provider-backed generation pipeline. No procedural substitute is available."
    )

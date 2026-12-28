import json
import os
from pathlib import Path

import numpy as np


def _model_path():
    root = Path(os.getenv("LUQMIND_MODEL_LIBRARY", "~/.luqmind/models")).expanduser() / "3d"
    if not root.is_dir():
        raise FileNotFoundError("No 3D ONNX model folder exists at " + str(root) + ". Add your existing .onnx model to the 3d model library.")
    models = sorted(root.glob("*.onnx"), key=lambda item: (("3d" not in item.stem.casefold()), item.name.casefold()))
    if not models:
        raise FileNotFoundError("No .onnx model was found in the 3d model library: " + str(root))
    preferred = [item for item in models if "3d" in item.stem.casefold()]
    if len(preferred) == 1:
        return preferred[0]
    if len(models) == 1:
        return models[0]
    raise RuntimeError("Multiple 3D ONNX models were found. Name the intended model with '3d' so LuqMind can select it unambiguously.")


def _obj_from_points(values):
    points = np.asarray(values, dtype=np.float32)
    if points.ndim == 3:
        points = points[0]
    if points.ndim != 2 or points.shape[1] != 3 or len(points) < 4:
        raise ValueError("The ONNX output is not a supported Nx3 point cloud.")
    if not np.isfinite(points).all():
        raise ValueError("The ONNX model returned non-finite 3D coordinates.")
    from scipy.spatial import ConvexHull
    hull = ConvexHull(points)
    lines = ["# LuqMind local ONNX 3D output"]
    lines.extend("v %.7f %.7f %.7f" % tuple(point) for point in points)
    lines.extend("f " + " ".join(str(int(index) + 1) for index in face) for face in hull.simplices)
    return "\\n".join(lines) + "\\n"


def _decode_text_output(value):
    array = np.asarray(value)
    if array.dtype.kind in {"U", "S", "O"}:
        item = array.reshape(-1)[0]
        if isinstance(item, bytes):
            return item.decode("utf-8", "strict")
        return str(item)
    if array.ndim >= 3:
        array = np.argmax(array, axis=-1)
    tokens = array.reshape(-1).astype(np.int64).tolist()
    return bytes(token for token in tokens if 0 <= token <= 255 and token != 0).decode("utf-8", "replace")


def generate_learned_mesh(prompt, output_dir=None):
    prompt = str(prompt or "").strip()
    if not prompt or len(prompt) > 8000:
        raise ValueError("A 3D prompt between 1 and 8000 characters is required.")
    try:
        import onnxruntime as ort
    except ImportError as exc:
        raise RuntimeError("Install the local ONNX runtime with pip install 'luqmind[mesh]'. No external 3D API is used.") from exc
    model_path = _model_path()
    options = ort.SessionOptions()
    options.intra_op_num_threads = max(1, min(int(os.getenv("LUQMIND_3D_ONNX_THREADS", "2")), 8))
    session = ort.InferenceSession(str(model_path), sess_options=options, providers=["CPUExecutionProvider"])
    inputs = session.get_inputs()
    outputs = session.get_outputs()
    if not inputs or not outputs:
        raise RuntimeError("The selected 3D ONNX model has no usable inputs or outputs.")
    metadata_path = model_path.with_suffix(".json")
    metadata = {}
    if metadata_path.is_file():
        try:
            metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
        except Exception:
            metadata = {}
    input_by_name = {item.name: item for item in inputs}
    primary = inputs[0]
    input_name = str(metadata.get("input_name") or primary.name)
    if input_name not in input_by_name:
        raise RuntimeError("The 3D model metadata names an input that does not exist: " + input_name)
    spec = input_by_name[input_name]
    prompt_header = "# Prompt: " + prompt + "\\n"
    if "string" in str(spec.type).lower():
        feeds = {input_name: np.asarray([prompt_header], dtype=object)}
    elif "int64" in str(spec.type).lower() or "int32" in str(spec.type).lower():
        ids = list(prompt_header.encode("utf-8"))
        shape = spec.shape
        fixed_length = shape[-1] if shape and isinstance(shape[-1], int) and shape[-1] > 0 else None
        if fixed_length:
            ids = ids[-fixed_length:]
        feeds = {input_name: np.asarray([ids], dtype=np.int64 if "int64" in str(spec.type).lower() else np.int32)}
        for item in inputs:
            if item.name == input_name:
                continue
            if "attention_mask" in item.name:
                feeds[item.name] = np.ones_like(feeds[input_name], dtype=np.int64)
            elif "position_ids" in item.name:
                feeds[item.name] = np.arange(feeds[input_name].shape[-1], dtype=np.int64)[None, :]
            else:
                raise RuntimeError("Unsupported additional ONNX input: " + item.name)
    else:
        raise RuntimeError("Unsupported 3D ONNX input type: " + str(spec.type) + ". This adapter supports text or byte-token model inputs.")
    values = session.run(None, feeds)
    if len(values) == 1:
        output = values[0]
    else:
        preferred = metadata.get("output_name")
        output_index = next((index for index, item in enumerate(outputs) if item.name == preferred), 0)
        output = values[output_index]
    output_array = np.asarray(output)
    if output_array.ndim >= 2 and output_array.shape[-1] == 3 and output_array.dtype.kind == "f":
        obj = _obj_from_points(output_array)
    else:
        obj = _decode_text_output(output_array)
    if not obj.lstrip().startswith(("v ", "#", "o ")):
        raise RuntimeError("The selected ONNX model did not return OBJ text or a supported 3D point cloud. Its input/output contract needs a model-specific adapter.")
    from .artifact_review import review_obj
    review = review_obj(obj)
    if not review.get("passed"):
        raise RuntimeError("The local ONNX model output failed mesh validation: " + json.dumps(review.get("issues", [])))
    return {"model": model_path.name, "provider": "local_onnx_3d", "obj": obj, "review": review, "prompt": prompt}

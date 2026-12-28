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


def _metadata(model_path):
    for path in (model_path.with_suffix(".json"), Path(str(model_path) + ".json")):
        if path.is_file():
            try:
                value = json.loads(path.read_text(encoding="utf-8"))
                if isinstance(value, dict):
                    return value
            except Exception:
                pass
    return {}


def _feeds(inputs, primary, ids, dtype):
    shape = primary.shape
    fixed_length = shape[-1] if shape and isinstance(shape[-1], int) and shape[-1] > 0 else None
    active = ids[-fixed_length:] if fixed_length else ids
    active_length = len(active)
    padded = active + ([0] * (fixed_length - active_length) if fixed_length else [])
    feeds = {primary.name: np.asarray([padded], dtype=dtype)}
    for item in inputs:
        if item.name == primary.name:
            continue
        if "attention_mask" in item.name:
            mask = [1] * active_length + ([0] * (fixed_length - active_length) if fixed_length else [])
            feeds[item.name] = np.asarray([mask], dtype=np.int64)
        elif "position_ids" in item.name:
            positions = list(range(active_length)) + ([0] * (fixed_length - active_length) if fixed_length else [])
            feeds[item.name] = np.asarray([positions], dtype=np.int64)
        else:
            raise RuntimeError("Unsupported additional ONNX input: " + item.name)
    return feeds, active_length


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


def _decode_tokens(tokens):
    values = np.asarray(tokens).reshape(-1).astype(np.int64).tolist()
    return bytes(token for token in values if 0 < token <= 255).decode("utf-8", "replace")


def generate_learned_mesh(prompt, output_dir=None):
    prompt = str(prompt or "").strip()
    if not prompt or len(prompt) > 8000:
        raise ValueError("A 3D prompt between 1 and 8000 characters is required.")
    try:
        import onnxruntime as ort
    except ImportError as exc:
        raise RuntimeError("Install the local ONNX runtime with pip install 'luqmind[onnx3d]'. No external 3D API is used.") from exc
    model_path = _model_path()
    metadata = _metadata(model_path)
    options = ort.SessionOptions()
    options.intra_op_num_threads = max(1, min(int(os.getenv("LUQMIND_3D_ONNX_THREADS", "2")), 8))
    session = ort.InferenceSession(str(model_path), sess_options=options, providers=["CPUExecutionProvider"])
    inputs = session.get_inputs()
    outputs = session.get_outputs()
    if not inputs or not outputs:
        raise RuntimeError("The selected 3D ONNX model has no usable inputs or outputs.")
    input_name = str(metadata.get("input_name") or inputs[0].name)
    primary = next((item for item in inputs if item.name == input_name), None)
    if primary is None:
        raise RuntimeError("The 3D model metadata names an input that does not exist: " + input_name)
    prompt_header = "# LuqBot prompt: " + prompt + "\\n"
    model_config = metadata.get("config") if isinstance(metadata.get("config"), dict) else {}
    if "string" in str(primary.type).lower():
        feeds = {primary.name: np.asarray([prompt_header], dtype=object)}
        values = session.run(None, feeds)
        output = values[0]
        if np.asarray(output).dtype.kind in {"U", "S", "O"}:
            item = np.asarray(output).reshape(-1)[0]
            obj = item.decode("utf-8", "strict") if isinstance(item, bytes) else str(item)
        else:
            obj = _decode_tokens(output)
    elif "int64" in str(primary.type).lower() or "int32" in str(primary.type).lower():
        dtype = np.int64 if "int64" in str(primary.type).lower() else np.int32
        ids = list(prompt_header.encode("utf-8"))
        max_context = int(model_config.get("block_size", 1024))
        max_new_tokens = max(64, min(int(os.getenv("LUQMIND_3D_MAX_TOKENS", metadata.get("max_new_tokens", 1024))), 4096))
        output = None
        for _ in range(max_new_tokens):
            feeds, active_length = _feeds(inputs, primary, ids, dtype)
            values = session.run(None, feeds)
            selected = str(metadata.get("output_name") or outputs[0].name)
            output_index = next((index for index, item in enumerate(outputs) if item.name == selected), 0)
            output = np.asarray(values[output_index])
            if output.ndim >= 3 and output.shape[-1] > 3 and output.dtype.kind == "f":
                position = max(0, min(active_length - 1, output.shape[-2] - 1))
                next_token = int(np.argmax(output[0, position, :]))
                if next_token == 0:
                    break
                ids.append(next_token)
                if len(ids) > max_context:
                    ids = ids[-max_context:]
            else:
                break
        if output is None:
            raise RuntimeError("The 3D ONNX model did not return an output tensor.")
        if output.ndim >= 2 and output.shape[-1] == 3 and output.dtype.kind == "f":
            obj = _obj_from_points(output)
        elif output.ndim >= 3 and output.shape[-1] > 3 and output.dtype.kind == "f":
            generated = ids[len(prompt_header.encode("utf-8")):]
            obj = _decode_tokens(generated)
        else:
            obj = _decode_tokens(output)
    else:
        raise RuntimeError("Unsupported 3D ONNX input type: " + str(primary.type) + ". This adapter supports text or byte-token model inputs.")
    if not obj.lstrip().startswith(("v ", "#", "o ")):
        raise RuntimeError("The selected ONNX model did not return OBJ text or a supported 3D point cloud. Its input/output contract needs a model-specific adapter.")
    from .artifact_review import review_obj
    review = review_obj(obj)
    if not review.get("passed"):
        raise RuntimeError("The local ONNX model output failed mesh validation: " + json.dumps(review.get("issues", [])))
    return {"model": model_path.name, "provider": "local_onnx_3d", "obj": obj, "review": review, "prompt": prompt}

import base64
import hashlib
import io
import math
import random
import struct
import wave

def generate_sound_effect(prompt, duration=3.5):
    prompt = str(prompt).strip()
    if not prompt or len(prompt) > 4000:
        raise ValueError("Describe the sound in 1 to 4000 characters.")
    try:
        duration = float(duration)
    except (TypeError, ValueError):
        duration = 3.5
    duration = max(0.3, min(duration, 8.0))
    rate = 16000
    count = int(rate * duration)
    seed = int.from_bytes(hashlib.sha256(prompt.encode("utf-8")).digest()[:8], "big")
    rng = random.Random(seed)
    lower = prompt.lower()
    if any(word in lower for word in ("explosion", "impact", "boom", "crash")):
        mode = "impact"
    elif any(word in lower for word in ("laser", "sci-fi", "sci fi", "blaster", "zap")):
        mode = "laser"
    elif any(word in lower for word in ("whoosh", "swoosh", "wind", "swing")):
        mode = "whoosh"
    elif any(word in lower for word in ("ambient", "drone", "space", "underwater")):
        mode = "ambient"
    else:
        mode = "synth"
    samples = []
    phases = [0.0, 0.0, 0.0]
    for i in range(count):
        t = i / rate
        progress = i / max(1, count - 1)
        noise = rng.uniform(-1.0, 1.0)
        if mode == "impact":
            envelope = math.exp(-7.0 * progress)
            sweep = 105.0 - 65.0 * progress
            value = (0.72 * math.sin(2 * math.pi * sweep * t) + 0.52 * noise * math.exp(-11 * progress)) * envelope
        elif mode == "laser":
            freq = 1050.0 * math.exp(-4.2 * progress) + 75.0
            phases[0] += 2 * math.pi * freq / rate
            value = math.sin(phases[0]) * math.exp(-3.2 * progress) + 0.12 * noise * math.exp(-8 * progress)
        elif mode == "whoosh":
            envelope = math.sin(math.pi * progress) ** 1.4
            freq = 420.0 - 260.0 * progress
            phases[0] += 2 * math.pi * freq / rate
            value = (0.55 * noise + 0.45 * math.sin(phases[0])) * envelope
        elif mode == "ambient":
            envelope = 0.55 + 0.18 * math.sin(2 * math.pi * 0.18 * t)
            value = 0.0
            for j, freq in enumerate((110.0, 164.81, 220.0)):
                phases[j] += 2 * math.pi * freq / rate
                value += math.sin(phases[j]) / 3.0
            value *= envelope
            value += 0.025 * noise
        else:
            envelope = min(1.0, progress * 18.0) * math.exp(-1.6 * progress)
            freq = 330.0 + 220.0 * math.sin(progress * math.pi * 2.0)
            phases[0] += 2 * math.pi * freq / rate
            value = (0.68 * math.sin(phases[0]) + 0.18 * math.sin(phases[0] * 2.01) + 0.12 * noise) * envelope
        fade_in = min(1.0, i / max(1, int(rate * 0.015)))
        fade_out = min(1.0, (count - i) / max(1, int(rate * 0.06)))
        samples.append(max(-1.0, min(1.0, value * fade_in * fade_out * 0.82)))
    raw = struct.pack("<" + "h" * len(samples), *(int(sample * 32767) for sample in samples))
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(rate)
        output.writeframes(raw)
    return {
        "filename": "luqbot-sound-effect.wav",
        "mime_type": "audio/wav",
        "audio_base64": base64.b64encode(buffer.getvalue()).decode("ascii"),
        "duration_seconds": duration,
        "generator": "offline procedural synthesizer",
        "sound_style": mode
    }

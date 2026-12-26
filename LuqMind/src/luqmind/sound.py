import base64
import hashlib
import io
import math
import random
import struct
import wave


class MiniAudioModel:
    sample_rate = 22050
    styles = {
        "impact": ("explosion", "impact", "boom", "crash", "hit", "punch", "thunder"),
        "laser": ("laser", "sci-fi", "sci fi", "blaster", "zap", "beam", "space gun"),
        "whoosh": ("whoosh", "swoosh", "wind", "swing", "flyby", "swipe"),
        "ambient": ("ambient", "drone", "space", "underwater", "atmosphere", "calm"),
        "rain": ("rain", "storm", "shower", "drizzle"),
        "footsteps": ("footstep", "walking", "running", "steps", "foot fall"),
        "heartbeat": ("heartbeat", "heart beat", "pulse", "heartbeat"),
        "bell": ("bell", "chime", "ding", "notification", "ring"),
        "alarm": ("alarm", "siren", "warning", "alert"),
        "engine": ("engine", "motor", "car", "vehicle", "machine"),
        "water": ("water", "ocean", "waves", "river", "splash"),
        "bird": ("bird", "chirp", "tweet", "forest"),
    }

    def _style(self, prompt):
        lower = prompt.casefold()
        for style, words in self.styles.items():
            if any(word in lower for word in words):
                return style
        return "synth"

    def generate(self, prompt, duration=3.5):
        prompt = str(prompt).strip()
        if not prompt or len(prompt) > 4000:
            raise ValueError("Describe the sound in 1 to 4000 characters.")
        try:
            duration = float(duration)
        except (TypeError, ValueError):
            duration = 3.5
        duration = max(0.3, min(duration, 8.0))
        rate = self.sample_rate
        count = int(rate * duration)
        seed = int.from_bytes(hashlib.sha256(prompt.encode("utf-8")).digest()[:8], "big")
        rng = random.Random(seed)
        style = self._style(prompt)
        phases = [0.0, 0.0, 0.0, 0.0]
        samples = []
        low_noise = 0.0
        for index in range(count):
            t = index / rate
            p = index / max(1, count - 1)
            noise = rng.uniform(-1.0, 1.0)
            value = 0.0
            if style == "impact":
                env = math.exp(-7.5 * p)
                freq = 125.0 - 82.0 * p
                phases[0] += 2 * math.pi * freq / rate
                value = (0.65 * math.sin(phases[0]) + 0.42 * noise * math.exp(-10 * p)) * env
            elif style == "laser":
                freq = 1250.0 * math.exp(-4.5 * p) + 65.0
                phases[0] += 2 * math.pi * freq / rate
                value = math.sin(phases[0]) * math.exp(-2.8 * p) + 0.18 * noise * math.exp(-8 * p)
            elif style == "whoosh":
                env = math.sin(math.pi * p) ** 1.6
                low_noise = low_noise * 0.92 + noise * 0.08
                freq = 480.0 - 300.0 * p
                phases[0] += 2 * math.pi * freq / rate
                value = (0.68 * low_noise + 0.32 * math.sin(phases[0])) * env
            elif style == "ambient":
                env = 0.58 + 0.16 * math.sin(2 * math.pi * 0.16 * t)
                for j, freq in enumerate((110.0, 164.81, 220.0, 277.18)):
                    phases[j] += 2 * math.pi * freq / rate
                    value += math.sin(phases[j]) * (0.23 if j < 3 else 0.12)
                value = value * env + noise * 0.018
            elif style == "rain":
                low_noise = low_noise * 0.94 + noise * 0.06
                droplets = (noise ** 9) * 0.9
                value = low_noise * 0.22 + droplets * (0.25 + 0.2 * rng.random())
            elif style == "footsteps":
                beat = (t * 2.15) % 1.0
                pulse = math.exp(-((beat - 0.08) / 0.055) ** 2)
                freq = 72.0 + 24.0 * math.exp(-beat * 12)
                phases[0] += 2 * math.pi * freq / rate
                value = pulse * (0.72 * math.sin(phases[0]) + 0.16 * noise)
            elif style == "heartbeat":
                beat = t % 0.82
                first = math.exp(-((beat - 0.08) / 0.055) ** 2)
                second = 0.62 * math.exp(-((beat - 0.23) / 0.07) ** 2)
                phases[0] += 2 * math.pi * 58.0 / rate
                value = (first + second) * (0.72 * math.sin(phases[0]) + 0.18 * noise)
            elif style == "bell":
                env = math.exp(-4.0 * p)
                for j, freq in enumerate((660.0, 990.0, 1320.0, 1760.0)):
                    phases[j] += 2 * math.pi * freq / rate
                    value += math.sin(phases[j]) * (0.42 / (j + 1))
                value *= env
            elif style == "alarm":
                freq = 620.0 if int(t * 3.2) % 2 == 0 else 880.0
                phases[0] += 2 * math.pi * freq / rate
                value = 0.58 * math.sin(phases[0]) + 0.06 * noise
            elif style == "engine":
                rev = 72.0 + 32.0 * (0.5 + 0.5 * math.sin(2 * math.pi * 0.7 * t))
                phases[0] += 2 * math.pi * rev / rate
                phases[1] += 2 * math.pi * rev * 2.03 / rate
                value = 0.56 * math.sin(phases[0]) + 0.22 * math.sin(phases[1]) + 0.12 * noise
            elif style == "water":
                low_noise = low_noise * 0.96 + noise * 0.04
                swell = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(2 * math.pi * 0.22 * t))
                value = (0.62 * low_noise + 0.16 * noise) * swell
            elif style == "bird":
                chirp = (t * 3.2) % 1.0
                env = math.sin(math.pi * min(1.0, chirp / 0.28)) if chirp < 0.28 else 0.0
                freq = 1500.0 + 700.0 * math.sin(chirp * 7.0)
                phases[0] += 2 * math.pi * freq / rate
                value = 0.58 * env * math.sin(phases[0]) + 0.025 * noise
            else:
                env = min(1.0, p * 16.0) * math.exp(-1.45 * p)
                freq = 260.0 + 260.0 * math.sin(p * math.pi * 2.0)
                phases[0] += 2 * math.pi * freq / rate
                phases[1] += 2 * math.pi * freq * 2.01 / rate
                value = (0.62 * math.sin(phases[0]) + 0.24 * math.sin(phases[1]) + 0.12 * noise) * env
            fade_in = min(1.0, index / max(1, int(rate * 0.012)))
            fade_out = min(1.0, (count - index) / max(1, int(rate * 0.075)))
            samples.append(value * fade_in * fade_out)
        peak = max((abs(sample) for sample in samples), default=1.0) or 1.0
        gain = min(0.88 / peak, 1.8)
        raw = struct.pack("<" + "h" * len(samples), *(int(max(-1.0, min(1.0, sample * gain)) * 32767) for sample in samples))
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
            "sample_rate": rate,
            "generator": "LuqMind Mini Audio Model v1",
            "model": "luqmind-mini-audio-v1",
            "sound_style": style
        }


def generate_sound_effect(prompt, duration=3.5):
    return MiniAudioModel().generate(prompt, duration)

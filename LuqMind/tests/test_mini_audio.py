import base64
import io
import unittest
import wave

from luqmind.sound import MiniAudioModel, generate_sound_effect


class MiniAudioTests(unittest.TestCase):
    def test_generates_playable_wav(self):
        result = generate_sound_effect("A short laser zap", 0.4)
        self.assertEqual(result["model"], "luqmind-mini-audio-v1")
        self.assertEqual(result["sound_style"], "laser")
        data = base64.b64decode(result["audio_base64"])
        with wave.open(io.BytesIO(data), "rb") as wav:
            self.assertEqual(wav.getnchannels(), 1)
            self.assertEqual(wav.getsampwidth(), 2)
            self.assertEqual(wav.getframerate(), 22050)
            self.assertGreater(wav.getnframes(), 1000)

    def test_prompt_generation_is_repeatable(self):
        model = MiniAudioModel()
        first = model.generate("rain on a roof", 0.3)["audio_base64"]
        second = model.generate("rain on a roof", 0.3)["audio_base64"]
        self.assertEqual(first, second)

    def test_recognizes_multiple_sound_styles(self):
        model = MiniAudioModel()
        self.assertEqual(model.generate("Footsteps walking on gravel", 0.3)["sound_style"], "footsteps")
        self.assertEqual(model.generate("A soft bell chime", 0.3)["sound_style"], "bell")
        self.assertEqual(model.generate("Ocean waves", 0.3)["sound_style"], "water")


if __name__ == "__main__":
    unittest.main()

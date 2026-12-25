import hashlib
import math
import re

class RecursiveConceptEvolution:
    def __init__(self, dimension=128, step_size=0.15):
        if dimension < 8:
            raise ValueError("dimension must be at least 8")
        if not 0.0 <= step_size <= 1.0:
            raise ValueError("step_size must be between 0 and 1")
        self.dimension = dimension
        self.step_size = step_size
        self.state = [0.0] * dimension

    def encode(self, text):
        vector = [0.0] * self.dimension
        for token in re.findall(r"[\w'-]+", text.lower()):
            digest = hashlib.blake2b(token.encode("utf-8"), digest_size=8).digest()
            value = int.from_bytes(digest, "big")
            index = value % self.dimension
            sign = 1.0 if (value >> 9) & 1 else -1.0
            vector[index] += sign
        return self._normalize(vector)

    @staticmethod
    def _normalize(vector):
        norm = math.sqrt(sum(value * value for value in vector))
        return [value / norm for value in vector] if norm else vector

    def update(self, observation, reward=1.0):
        reward = float(reward)
        if not 0.0 <= reward <= 1.0:
            raise ValueError("reward must be between 0 and 1")
        encoded = self.encode(observation)
        eta = self.step_size
        mixed = [
            (1.0 - eta) * current + eta * reward * incoming
            for current, incoming in zip(self.state, encoded)
        ]
        self.state = self._normalize(mixed)
        return tuple(self.state)

    def similarity(self, text):
        encoded = self.encode(text)
        return sum(a * b for a, b in zip(self.state, encoded))

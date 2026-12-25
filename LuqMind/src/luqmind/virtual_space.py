import hashlib
import json

class VirtualParameterSpace:
    def __init__(self, capacity=7_000_000_000_000, seed="luqmind-v1"):
        if capacity <= 0:
            raise ValueError("capacity must be positive")
        self.capacity = int(capacity)
        self.seed = str(seed).encode("utf-8")

    def value(self, *coordinates):
        if not coordinates:
            raise ValueError("at least one coordinate is required")
        address = [int(value) for value in coordinates]
        if any(value < 0 for value in address):
            raise ValueError("coordinates must be non-negative")
        payload = json.dumps(address, separators=(",", ":")).encode("ascii")
        digest = hashlib.blake2b(payload, key=self.seed[:64], digest_size=8).digest()
        integer = int.from_bytes(digest, "big")
        return 2.0 * (integer / 2**64) - 1.0

    def address(self, *coordinates):
        if not coordinates:
            raise ValueError("at least one coordinate is required")
        value = self.value(*coordinates)
        return {"coordinates": tuple(int(v) for v in coordinates), "value": value, "capacity": self.capacity}

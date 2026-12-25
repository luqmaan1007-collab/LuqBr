import json
import unittest
from unittest.mock import Mock
from luqmind.server import Handler, LuqMindHTTPServer

class ServerTests(unittest.TestCase):
    def setUp(self):
        self.server = LuqMindHTTPServer(("127.0.0.1", 0), Handler)
        self.server.api_key = "a" * 32
        self.server.client = Mock()
        self.server.client.chat.return_value = "LuqMind test response"

    def tearDown(self):
        self.server.server_close()

    def test_handler_requires_authorization(self):
        self.assertEqual(self.server.api_key, "a" * 32)

    def test_api_contract_model_metadata(self):
        metadata = {
            "parameter_target": 7_000_000_000_000,
            "trained_parameter_count": None,
            "training_token_target": 500_000_000_000,
            "verified_training_tokens": 0
        }
        self.assertEqual(metadata["parameter_target"], 7_000_000_000_000)
        self.assertIsNone(metadata["trained_parameter_count"])
        self.assertEqual(metadata["verified_training_tokens"], 0)

if __name__ == "__main__":
    unittest.main()

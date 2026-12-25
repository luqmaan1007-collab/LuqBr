import json
import unittest
from unittest.mock import patch

from luqmind.api import APIError, OpenAICompatibleClient
from luqmind.config import Config

class Response:
    def __init__(self, body):
        self.body = body
    def __enter__(self):
        return self
    def __exit__(self, *args):
        return False
    def read(self, size=-1):
        return self.body

class APIClientTests(unittest.TestCase):
    def setUp(self):
        self.config = Config(
            api_base_url="https://provider.example/v1",
            api_key="test-key",
            model="test-model",
            timeout_seconds=5,
            memory_path=":memory:"
        )
        self.client = OpenAICompatibleClient(self.config)

    @patch("luqmind.api.urlopen")
    def test_chat_sends_compatible_request(self, mocked):
        body = json.dumps({
            "choices": [{"message": {"content": "Hello from provider"}}]
        }).encode()
        mocked.return_value = Response(body)
        result = self.client.chat([{"role": "user", "content": "Hello"}])
        self.assertEqual(result, "Hello from provider")
        request = mocked.call_args.args[0]
        self.assertEqual(request.full_url, "https://provider.example/v1/chat/completions")
        self.assertEqual(request.get_header("Authorization"), "Bearer test-key")
        payload = json.loads(request.data.decode())
        self.assertEqual(payload["model"], "test-model")
        self.assertFalse(payload["stream"])

    @patch("luqmind.api.urlopen")
    def test_rejects_unexpected_response(self, mocked):
        mocked.return_value = Response(b'{"unexpected": true}')
        with self.assertRaises(APIError):
            self.client.chat([{"role": "user", "content": "Hello"}])

if __name__ == "__main__":
    unittest.main()

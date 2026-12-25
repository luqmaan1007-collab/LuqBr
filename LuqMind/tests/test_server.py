import json
import threading
import unittest
from http.client import HTTPConnection
from unittest.mock import Mock
from luqmind.server import Handler, LuqMindHTTPServer

class ServerTests(unittest.TestCase):
    def setUp(self):
        self.server = LuqMindHTTPServer(("127.0.0.1", 0), Handler)
        self.server.api_key = "a" * 32
        self.server.client = Mock()
        self.server.client.chat.return_value = "LuqMind test response"
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.connection = HTTPConnection("127.0.0.1", self.server.server_port, timeout=3)

    def tearDown(self):
        self.connection.close()
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=3)

    def test_health_is_public(self):
        self.connection.request("GET", "/health")
        response = self.connection.getresponse()
        payload = json.loads(response.read())
        self.assertEqual(response.status, 200)
        self.assertEqual(payload["status"], "ok")

    def test_models_requires_key_and_reports_targets_as_unverified(self):
        self.connection.request("GET", "/v1/models")
        response = self.connection.getresponse()
        response.read()
        self.assertEqual(response.status, 401)

        self.connection.request("GET", "/v1/models", headers={"Authorization": "Bearer " + self.server.api_key})
        response = self.connection.getresponse()
        payload = json.loads(response.read())
        self.assertEqual(response.status, 200)
        model = payload["data"][0]
        self.assertEqual(model["parameter_target"], 7_000_000_000_000)
        self.assertIsNone(model["trained_parameter_count"])
        self.assertEqual(model["training_token_target"], 500_000_000_000)
        self.assertEqual(model["verified_training_tokens"], 0)

    def test_chat_completions_gateway(self):
        body = json.dumps({
            "model": "luqmind-v1",
            "messages": [{"role": "user", "content": "Hello"}],
            "stream": False
        })
        self.connection.request(
            "POST", "/v1/chat/completions", body=body,
            headers={
                "Authorization": "Bearer " + self.server.api_key,
                "Content-Type": "application/json"
            }
        )
        response = self.connection.getresponse()
        payload = json.loads(response.read())
        self.assertEqual(response.status, 200)
        self.assertEqual(payload["choices"][0]["message"]["content"], "LuqMind test response")
        self.server.client.chat.assert_called_once()

if __name__ == "__main__":
    unittest.main()

import json
import tempfile
import threading
import unittest
from http.client import HTTPConnection
from unittest.mock import Mock
from luqmind.server import Handler, KeyStore, LuqMindHTTPServer

class ServerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.server = LuqMindHTTPServer(("127.0.0.1", 0), Handler)
        self.server.api_key = "a" * 32
        self.server.admin_key = "b" * 40
        self.server.key_store = KeyStore(self.temp.name + "/keys.sqlite3")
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
        self.temp.cleanup()

    def request_json(self, method, path, payload=None, key=None):
        headers = {}
        if payload is not None:
            headers["Content-Type"] = "application/json"
        if key:
            headers["Authorization"] = "Bearer " + key
        self.connection.request(method, path, body=json.dumps(payload) if payload is not None else None, headers=headers)
        response = self.connection.getresponse()
        return response.status, json.loads(response.read())

    def test_health_is_public(self):
        status, payload = self.request_json("GET", "/health")
        self.assertEqual(status, 200)
        self.assertEqual(payload["status"], "ok")

    def test_models_requires_key_and_reports_unverified_targets(self):
        status, _ = self.request_json("GET", "/v1/models")
        self.assertEqual(status, 401)
        status, payload = self.request_json("GET", "/v1/models", key=self.server.api_key)
        self.assertEqual(status, 200)
        model = payload["data"][0]
        self.assertEqual(model["parameter_target"], 7_000_000_000_000)
        self.assertIsNone(model["trained_parameter_count"])
        self.assertEqual(model["training_token_target"], 500_000_000_000)
        self.assertEqual(model["verified_training_tokens"], 0)

    def test_create_list_and_revoke_api_key(self):
        status, _ = self.request_json("POST", "/v1/keys", {"name": "No admin"}, key="wrong")
        self.assertEqual(status, 401)
        status, created = self.request_json("POST", "/v1/keys", {"name": "Android"}, key=self.server.admin_key)
        self.assertEqual(status, 201)
        self.assertTrue(created["key"].startswith("lm_"))
        status, listing = self.request_json("GET", "/v1/keys", key=self.server.admin_key)
        self.assertEqual(status, 200)
        self.assertEqual(len(listing["data"]), 1)
        self.assertNotIn("key", listing["data"][0])
        status, _ = self.request_json("GET", "/v1/models", key=created["key"])
        self.assertEqual(status, 200)
        status, revoked = self.request_json("DELETE", "/v1/keys/" + created["id"], key=self.server.admin_key)
        self.assertEqual(status, 200)
        status, _ = self.request_json("GET", "/v1/models", key=created["key"])
        self.assertEqual(status, 401)
        self.assertTrue(revoked["revoked"])

    def test_chat_completions_gateway(self):
        body = {"model": "luqmind-v1", "messages": [{"role": "user", "content": "Hello"}], "stream": False}
        status, payload = self.request_json("POST", "/v1/chat/completions", body, self.server.api_key)
        self.assertEqual(status, 200)
        self.assertEqual(payload["choices"][0]["message"]["content"], "LuqMind test response")
        self.server.client.chat.assert_called_once()

if __name__ == "__main__":
    unittest.main()

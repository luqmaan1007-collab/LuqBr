import json
import os
import tempfile
import threading
import unittest
from unittest.mock import patch
from http.client import HTTPConnection
from luqmind.server import Handler, KeyStore, LuqMindHTTPServer
from luqmind.auth import AuthStore
from luqmind.conversations import ConversationStore

class FakeModel:
    calls = []
    metadata = {
        "parameter_count": 1234,
        "training_bytes": 2048,
        "training_steps": 10,
        "training_tokens_processed": 640
    }

    def stream(self, messages, max_tokens):
        self.calls.append(max_tokens)
        yield "LuqMind "
        yield "local response"

class ServerTests(unittest.TestCase):
    def setUp(self):
        self.old_chat_env = {name: os.environ.get(name) for name in ("LUQMIND_CHAT_URL", "LUQMIND_CHAT_API_KEY", "LUQMIND_CHAT_MODEL")}
        os.environ["LUQMIND_CHAT_URL"] = "https://provider.test/v1"
        os.environ["LUQMIND_CHAT_API_KEY"] = "test-key"
        os.environ["LUQMIND_CHAT_MODEL"] = "test-model"
        self.temp = tempfile.TemporaryDirectory()
        self.server = LuqMindHTTPServer(("127.0.0.1", 0), Handler)
        self.server.admin_key = "b" * 40
        self.server.key_store = KeyStore(self.temp.name + "/keys.sqlite3")
        self.server.auth_store = AuthStore(self.temp.name + "/accounts.sqlite3")
        self.server.conversation_store = ConversationStore(self.temp.name + "/conversations.sqlite3")
        self.server.model = FakeModel()
        self.server.chat_stream = self.server.model.stream
        self.server.max_tokens = 20
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.connection = HTTPConnection("127.0.0.1", self.server.server_port, timeout=3)
        self.key = self.server.key_store.create("test")["key"]

    def tearDown(self):
        self.connection.close()
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=3)
        self.temp.cleanup()
        for name, value in self.old_chat_env.items():
            if value is None:
                os.environ.pop(name, None)
            else:
                os.environ[name] = value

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
        self.assertEqual(payload["backend"], "independent_local_model")
        self.assertTrue(payload["chat_ready"])

    def test_models_requires_key_and_reports_actual_model_metadata(self):
        status, _ = self.request_json("GET", "/v1/models")
        self.assertEqual(status, 401)
        status, payload = self.request_json("GET", "/v1/models", key=self.key)
        self.assertEqual(status, 200)
        model = payload["data"][0]
        self.assertEqual(model["parameter_target"], 4_000_000_000_000)
        self.assertIsNone(model["trained_parameter_count"])
        self.assertEqual(model["local_checkpoint_parameter_count"], 1234)
        self.assertEqual(model["provider_model"], "test-model")
        self.assertEqual(model["training_token_target"], 2_000_000_000_000)
        self.assertEqual(model["verified_training_tokens"], 640)
        self.assertTrue(model["external_model_provider"])

    def test_create_list_and_revoke_api_key(self):
        status, _ = self.request_json("POST", "/v1/keys", {"name": "No admin"}, key="wrong")
        self.assertEqual(status, 401)
        status, created = self.request_json("POST", "/v1/keys", {"name": "Android"}, key=self.server.admin_key)
        self.assertEqual(status, 201)
        self.assertTrue(created["key"].startswith("lm_"))
        status, listing = self.request_json("GET", "/v1/keys", key=self.server.admin_key)
        self.assertEqual(status, 200)
        self.assertEqual(len(listing["data"]), 2)
        self.assertNotIn("key", listing["data"][0])
        status, _ = self.request_json("GET", "/v1/models", key=created["key"])
        self.assertEqual(status, 200)
        status, revoked = self.request_json("DELETE", "/v1/keys/" + created["id"], key=self.server.admin_key)
        self.assertEqual(status, 200)
        status, _ = self.request_json("GET", "/v1/models", key=created["key"])
        self.assertEqual(status, 401)
        self.assertTrue(revoked["revoked"])

    def test_account_api_keys_are_scoped_and_revocable(self):
        account = self.server.auth_store.register("tester", "a-very-long-password")
        token = account["token"]
        status, created = self.request_json("POST", "/v1/account/keys", {"name": "My game", "model": "luqmind-v1"}, token)
        self.assertEqual(status, 201)
        self.assertTrue(created["key"].startswith("lm_"))
        status, listing = self.request_json("GET", "/v1/account/keys", key=token)
        self.assertEqual(status, 200)
        self.assertEqual(len(listing["data"]), 1)
        self.assertEqual(listing["data"][0]["model"], "luqmind-v1")
        status, revoked = self.request_json("DELETE", "/v1/account/keys/" + created["id"], key=token)
        self.assertEqual(status, 200)
        self.assertTrue(revoked["revoked"])
        status, listing = self.request_json("GET", "/v1/account/keys", key=token)
        self.assertEqual(listing["data"], [])

    def test_file_upload_returns_extracted_text(self):
        import base64
        payload = {
            "filename": "notes.txt",
            "mime_type": "text/plain",
            "data": base64.b64encode(b"hello LuqMind").decode("ascii")
        }
        with patch.dict(os.environ, {"LUQMIND_UPLOAD_DIR": self.temp.name + "/uploads"}):
            status, result = self.request_json("POST", "/v1/uploads", payload, self.key)
        self.assertEqual(status, 201)
        self.assertEqual(result["filename"], "notes.txt")
        self.assertEqual(result["text"], "hello LuqMind")

    def test_image_analysis_falls_back_to_local_qwen_vision(self):
        payload = {"image_base64": "aGVsbG8=", "mime_type": "image/png", "prompt": "Describe it"}
        with patch("luqmind.server.analyze_image", side_effect=RuntimeError("No external vision provider")), patch("luqmind.server.qwen_vision", return_value={"text": "A red bicycle.", "provider": "local_ollama"}):
            status, result = self.request_json("POST", "/v1/vision/analyze", payload, self.key)
        self.assertEqual(status, 200)
        self.assertEqual(result["text"], "A red bicycle.")
        self.assertEqual(result["provider"], "local_ollama")

    def test_csv_analysis_endpoint_requires_auth_and_returns_statistics(self):
        payload = {"csv_text": chr(10).join(["name,score", "A,10", "B,20", "C,30"])}
        status, _ = self.request_json("POST", "/v1/data/analyze", payload)
        self.assertEqual(status, 401)
        status, result = self.request_json("POST", "/v1/data/analyze", payload, self.key)
        self.assertEqual(status, 200)
        self.assertEqual(result["rows"], 3)
        self.assertEqual(result["columns"], 2)
        score = next(item for item in result["column_summary"] if item["column"] == "score")
        self.assertEqual(score["mean"], 20)
        self.assertEqual(score["median"], 20)

    def test_cors_allows_the_github_pages_origin(self):
        self.connection.request("GET", "/health", headers={"Origin": "https://luqmaan1007-collab.github.io"})
        response = self.connection.getresponse()
        response.read()
        self.assertEqual(response.getheader("Access-Control-Allow-Origin"), "https://luqmaan1007-collab.github.io")

    def test_chat_completions_uses_local_model(self):
        body = {"model": "luqmind-v1", "messages": [{"role": "user", "content": "What is 2 + 2?"}], "stream": False}
        status, payload = self.request_json("POST", "/v1/chat/completions", body, self.key)
        self.assertEqual(status, 200)
        self.assertEqual(payload["choices"][0]["message"]["content"], "LuqMind local response")

    def test_review_blocks_gibberish_before_sending(self):
        class GibberishModel:
            metadata = FakeModel.metadata
            def stream(self, messages, max_tokens):
                yield "Subtracks for wain independent usit ested services. The dis a varialion fonter controllers programp, a short metative a plightly large, and from meshis pregeneraterate fastic ontrosmal using inputs. Use more not fixe a bike the base the sevent steps the calls."
        self.server.model = GibberishModel()
        self.server.chat_stream = self.server.model.stream
        body = {"model": "luqmind-v1", "messages": [{"role": "user", "content": "Can you help me make an app?"}], "stream": False}
        status, payload = self.request_json("POST", "/v1/chat/completions", body, self.key)
        self.assertEqual(status, 200)
        answer = payload["choices"][0]["message"]["content"]
        self.assertNotIn("Subtracks", answer)
        self.assertIn("try again", answer)

    def test_review_keeps_swedish_for_swedish_user(self):
        class EnglishModel:
            metadata = FakeModel.metadata
            def stream(self, messages, max_tokens):
                yield "I can help you with the code and explain the next steps."
        self.server.model = EnglishModel()
        self.server.chat_stream = self.server.model.stream
        body = {"model": "luqmind-v1", "messages": [{"role": "user", "content": "Kan du hjälpa mig att fixa den här koden och göra projektet bättre?"}], "stream": False}
        status, payload = self.request_json("POST", "/v1/chat/completions", body, self.key)
        self.assertEqual(status, 200)
        answer = payload["choices"][0]["message"]["content"]
        self.assertIn("Försök igen", answer)

    def test_chat_effort_token_budget_is_honored(self):
        body = {"model": "luqmind-v1", "messages": [{"role": "user", "content": "Hello"}], "stream": True, "max_tokens": 7}
        self.connection.request("POST", "/v1/chat/completions", body=json.dumps(body), headers={"Content-Type": "application/json", "Authorization": "Bearer " + self.key})
        response = self.connection.getresponse()
        response.read()
        self.assertEqual(response.status, 200)
        self.assertIn(7, self.server.model.calls)

    def test_chat_completions_streams_server_sent_events(self):
        body = {"model": "luqmind-v1", "messages": [{"role": "user", "content": "What is 2 + 2?"}], "stream": True}
        self.connection.request("POST", "/v1/chat/completions", body=json.dumps(body), headers={"Content-Type": "application/json", "Authorization": "Bearer " + self.key})
        response = self.connection.getresponse()
        stream = response.read().decode("utf-8")
        self.assertEqual(response.status, 200)
        self.assertIn("text/event-stream", response.getheader("Content-Type"))
        self.assertIn("LuqMind ", stream)
        self.assertIn("data: [DONE]", stream)


    def test_account_conversations_can_be_saved_listed_opened_and_deleted(self):
        account = self.server.auth_store.register("chatuser", "a-very-long-test-password")
        token = account["token"]
        status, saved = self.request_json("POST", "/v1/conversations/save", {
            "id": "chat-123",
            "messages": [
                {"role": "user", "content": "Remember my project LuqWave."},
                {"role": "assistant", "content": "LuqWave is your project."}
            ]
        }, key=token)
        self.assertEqual(status, 200)
        self.assertEqual(saved["id"], "chat-123")
        status, listing = self.request_json("GET", "/v1/conversations", key=token)
        self.assertEqual(status, 200)
        self.assertEqual(listing["data"][0]["id"], "chat-123")
        status, opened = self.request_json("GET", "/v1/conversations/chat-123", key=token)
        self.assertEqual(status, 200)
        self.assertEqual(len(opened["messages"]), 2)
        status, deleted = self.request_json("DELETE", "/v1/conversations/chat-123", key=token)
        self.assertEqual(status, 200)
        self.assertTrue(deleted["deleted"])

    def test_agent_selects_tools_from_model_decisions(self):
        class PlanningModel:
            metadata = FakeModel.metadata
            def __init__(self):
                self.calls = 0
            def stream(self, messages, max_tokens):
                self.calls += 1
                if self.calls == 1:
                    yield '{"tool":"project_write_file","arguments":{"path":"hello.py","content":"print(1 + 1)"},"done":false}'
                elif self.calls == 2:
                    yield '{"tool":"project_validate","arguments":{},"done":false}'
                elif self.calls == 3:
                    yield '{"tool":"project_package_zip","arguments":{"name":"agent-test"},"done":false}'
                else:
                    yield "Created and statically validated the project."
        self.server.model = PlanningModel()
        self.server.chat_stream = self.server.model.stream
        body = {"messages": [{"role": "user", "content": "Create a tiny Python project, validate it and package it."}], "stream": True}
        self.connection.request("POST", "/v1/agent/runs", body=json.dumps(body), headers={"Content-Type": "application/json", "Authorization": "Bearer " + self.key})
        response = self.connection.getresponse()
        stream = response.read().decode("utf-8")
        self.assertEqual(response.status, 200)
        self.assertIn("project_write_file", stream)
        self.assertIn("project_validate", stream)
        self.assertIn("project_package_zip", stream)
        self.assertIn("run.completed", stream)

    def test_agent_can_pause_for_skippable_clarification(self):
        class QuestionModel:
            metadata = FakeModel.metadata
            calls = 0
            def stream(self, messages, max_tokens):
                self.calls += 1
                yield '{"ask":"Which output format should I use?"}'
        model = QuestionModel()
        self.server.model = model
        self.server.chat_stream = model.stream
        body = {"messages": [{"role": "user", "content": "Create a document for me."}], "stream": True}
        self.connection.request("POST", "/v1/agent/runs", body=json.dumps(body), headers={"Content-Type": "application/json", "Authorization": "Bearer " + self.key})
        response = self.connection.getresponse()
        stream = response.read().decode("utf-8")
        self.assertEqual(response.status, 200)
        self.assertIn("agent.question", stream)
        self.assertIn("Which output format should I use?", stream)
        self.assertIn('"status": "waiting_for_user"', stream)
        self.assertNotIn("tool.started", stream)
        self.assertEqual(model.calls, 1)

if __name__ == "__main__":
    unittest.main()

import json
import unittest
from unittest.mock import patch

from luqmind.qwen_partner import QwenUnavailable, qwen_chat, qwen_config, qwen_vision


class Response:
    def __init__(self, value):
        self.value = value

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def read(self, size):
        return json.dumps(self.value).encode("utf-8")


class QwenPartnerTests(unittest.TestCase):
    @patch.dict("os.environ", {"LUQMIND_QWEN_URL": "http://127.0.0.1:11434", "LUQMIND_LOCAL_MODEL": "gpt-oss:20b", "LUQMIND_QWEN_ENABLED": "1"}, clear=False)
    @patch("luqmind.qwen_partner.urllib.request.urlopen")
    def test_sends_messages_to_local_ollama(self, urlopen):
        urlopen.return_value = Response({"message": {"content": "Hello from OpenAI gpt-oss."}})
        result = qwen_chat([{"role": "user", "content": "Hi"}], 80)
        self.assertEqual(result, "Hello from OpenAI gpt-oss.")
        request = urlopen.call_args.args[0]
        self.assertEqual(request.full_url, "http://127.0.0.1:11434/api/chat")
        payload = json.loads(request.data.decode("utf-8"))
        self.assertEqual(payload["model"], "gpt-oss:20b")
        self.assertFalse(payload["stream"])
        self.assertFalse(payload["think"])
        self.assertEqual(urlopen.call_args.kwargs["timeout"], 8)

    @patch.dict("os.environ", {"LUQMIND_QWEN_URL": "http://127.0.0.1:11434", "LUQMIND_LOCAL_MODEL": "gpt-oss:20b", "LUQMIND_QWEN_VISION_MODEL": "qwen2.5vl:3b", "LUQMIND_QWEN_ENABLED": "1"}, clear=False)
    @patch("luqmind.qwen_partner.urllib.request.urlopen")
    def test_local_vision_sends_image_to_ollama(self, urlopen):
        urlopen.return_value = Response({"message": {"content": "A red bicycle."}})
        result = qwen_vision("aGVsbG8=", "image/png", "Describe it")
        self.assertEqual(result["text"], "A red bicycle.")
        request = urlopen.call_args.args[0]
        payload = json.loads(request.data.decode("utf-8"))
        self.assertEqual(payload["messages"][0]["images"], ["aGVsbG8="])
        self.assertEqual(payload["model"], "qwen2.5vl:3b")

    @patch.dict("os.environ", {"LUQMIND_LOCAL_HELPER_ENABLED": "1"}, clear=False)
    def test_defaults_to_openai_gpt_oss_model(self):
        with patch.dict("os.environ", {"LUQMIND_LOCAL_MODEL": ""}, clear=False):
            self.assertEqual(qwen_config()[1], "gpt-oss:20b")

    @patch.dict("os.environ", {"LUQMIND_QWEN_ENABLED": "0"}, clear=False)
    def test_can_disable_partner(self):
        with self.assertRaises(QwenUnavailable):
            qwen_config()


if __name__ == "__main__":
    unittest.main()

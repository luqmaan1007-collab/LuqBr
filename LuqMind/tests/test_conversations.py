import tempfile
import unittest
from pathlib import Path

from luqmind.conversations import ConversationStore


class ConversationStoreTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.store = ConversationStore(Path(self.temp.name) / "conversations.sqlite3")

    def tearDown(self):
        self.temp.cleanup()

    def test_saves_lists_and_reopens_a_conversation(self):
        saved = self.store.save("user-a", "chat-1", [
            {"role": "user", "content": "Remember I am building LuqWave."},
            {"role": "assistant", "content": "LuqWave is your wireless networking project."}
        ])
        self.assertEqual(saved["title"], "Remember I am building LuqWave.")
        self.assertEqual(self.store.list("user-a")[0]["id"], "chat-1")
        reopened = self.store.get("user-a", "chat-1")
        self.assertEqual(len(reopened["messages"]), 2)

    def test_chat_history_is_isolated_between_accounts(self):
        self.store.save("user-a", "chat-a", [{"role": "user", "content": "Private conversation"}])
        self.assertEqual(self.store.list("user-b"), [])
        self.assertIsNone(self.store.get("user-b", "chat-a"))
        self.assertFalse(self.store.delete("user-b", "chat-a"))

    def test_recalls_relevant_context_from_older_chats(self):
        self.store.save("user-a", "chat-a", [
            {"role": "user", "content": "My project is called LuqWave and uses radio."},
            {"role": "assistant", "content": "We discussed a home-range radio prototype."}
        ])
        recalled = self.store.recall("user-a", "Tell me about LuqWave")
        self.assertEqual(len(recalled), 1)
        self.assertIn("LuqWave", recalled[0]["excerpt"])

    def test_updates_existing_chat_without_creating_duplicates(self):
        self.store.save("user-a", "chat-a", [{"role": "user", "content": "First question"}])
        self.store.save("user-a", "chat-a", [
            {"role": "user", "content": "First question"},
            {"role": "assistant", "content": "Answer"}
        ])
        self.assertEqual(len(self.store.list("user-a")), 1)
        self.assertEqual(len(self.store.get("user-a", "chat-a")["messages"]), 2)


if __name__ == "__main__":
    unittest.main()

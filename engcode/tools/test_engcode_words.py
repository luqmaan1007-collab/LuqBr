import importlib.util
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).with_name("engcode_words.py")
SPEC = importlib.util.spec_from_file_location("engcode_words", MODULE_PATH)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class WordExecutorTests(unittest.TestCase):
    def test_all_actions_are_safe_text_operations(self):
        cases = {
            "print": ("hello world", "hello world"),
            "uppercase": ("hello", "HELLO"),
            "lowercase": ("HELLO", "hello"),
            "titlecase": ("hello world", "Hello World"),
            "reverse": ("hello", "olleh"),
            "shout": ("hello", "HELLO!"),
            "count_chars": ("hello", "5"),
            "count_words": ("one two three", "3"),
        }
        for action, (value, expected) in cases.items():
            with self.subTest(action=action):
                self.assertEqual(module.execute(action, value), expected)

    def test_assignment_is_repeatable_and_unique(self):
        words = ["apple", "banana", "carrot", "date", "elderberry"]
        first = module.assign_words(words, 4, 17)
        second = module.assign_words(words, 4, 17)
        self.assertEqual(first, second)
        self.assertEqual(len(first), 4)

    def test_readme_contains_each_word_and_action(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "README.md"
            path.write_text("# Test\n", encoding="utf-8")
            mapping = {"apple": "uppercase", "banana": "count_words"}
            module.update_readme(path, mapping)
            text = path.read_text(encoding="utf-8")
            self.assertIn("| `apple` | `uppercase` |", text)
            self.assertIn("| `banana` | `count_words` |", text)


if __name__ == "__main__":
    unittest.main()

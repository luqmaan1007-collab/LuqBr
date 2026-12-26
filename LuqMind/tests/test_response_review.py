import unittest

from luqmind.response_review import detect_language, response_issues, safe_failure


class ResponseReviewTests(unittest.TestCase):
    def test_detects_english_and_swedish(self):
        self.assertEqual(detect_language("Can you help me make this project better and fix the code?"), "en")
        self.assertEqual(detect_language("Kan du hjälpa mig att fixa den här koden och göra projektet bättre?"), "sv")

    def test_flags_language_switch(self):
        issues = response_issues("Kan du hjälpa mig att fixa den här koden?", "Sure, I can help you fix the code and make it better.")
        self.assertIn("language_mismatch", issues)

    def test_flags_corrupted_and_repeated_output(self):
        self.assertIn("invalid_characters", response_issues("Hello there, how are you today?", "Bad\ufffd text"))
        self.assertIn("excessive_repetition", response_issues("Hello there, how are you today?", " ".join(["broken"] * 30)))

    def test_accepts_matching_language(self):
        self.assertEqual(response_issues("Can you help me with this code?", "Yes, I can help you with the code and explain each step."), [])

    def test_safe_failure_is_localized(self):
        self.assertIn("Försök igen", safe_failure("sv"))


if __name__ == "__main__":
    unittest.main()

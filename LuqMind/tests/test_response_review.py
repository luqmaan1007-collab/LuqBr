import unittest

from luqmind.response_review import detect_language, response_issues, safe_failure, greeting_response


class ResponseReviewTests(unittest.TestCase):
    def test_detects_single_word_greeting(self):
        self.assertEqual(detect_language("Hi"), "en")
        self.assertEqual(detect_language("Hello"), "en")

    def test_simple_greetings_bypass_unreliable_model_output(self):
        self.assertEqual(greeting_response("hi"), "Hi! How can I help?")
        self.assertEqual(greeting_response("Hello!"), "Hi! How can I help?")
        self.assertEqual(greeting_response("hej"), "Hej! Hur kan jag hjälpa dig?")
        self.assertIsNone(greeting_response("hi, can you fix my app?"))

    def test_flags_malformed_function_word_sequences(self):
        self.assertIn("broken_function_word_sequence", response_issues("Hi", "Subtract 7 from for examples, but sides, contre the base scorts, and subse cousing, progression on the seps prevent assumptions. Use soo controls hower hit earn a response."))

    def test_detects_english_and_swedish(self):
        self.assertEqual(detect_language("Can you help me make this project better and fix the code?"), "en")
        self.assertEqual(detect_language("Kan du hjälpa mig att fixa den här koden och göra projektet bättre?"), "sv")

    def test_flags_language_switch(self):
        issues = response_issues("Kan du hjälpa mig att fixa den här koden?", "Sure, I can help you fix the code and make it better.")
        self.assertIn("language_mismatch", issues)

    def test_flags_corrupted_and_repeated_output(self):
        self.assertIn("invalid_characters", response_issues("Hello there, how are you today?", "Bad\ufffd text"))
        self.assertIn("excessive_repetition", response_issues("Hello there, how are you today?", " ".join(["broken"] * 30)))

    def test_flags_random_word_fragments_from_gibberish_reply(self):
        prompt = "HI"
        answer = "Subtracks for wain independent usit ested services. The dis a varialion fonter controllers programp, a short metative a plightly large, and from meshis pregeneraterate fastic ontrosmal using inputs. Use more not fixe a bike the base the sevent steps the calls."
        self.assertIn("suspicious_word_fragments", response_issues(prompt, answer))
    def test_flags_the_reported_swedish_gibberish_reply(self):
        prompt = "Det dära va svaret använd en annan qwen model med ingen timeout eller wait limits gor reponses faster med att använda rust"
        answer = "Lasarmis, ese la vrse ntonta fio s dorse seponorurmondesintios l cantas es s s qure co doim ure, gragiatemeé un mo quesa Legíprm quemiímen steure po, qucumè Tompe gusinicuime staónt"
        self.assertTrue(response_issues(prompt, answer))

    def test_flags_one_word_nonanswers_to_real_requests(self):
        self.assertIn("nonresponsive_single_word", response_issues("make me a little app", "Estagur"))
        self.assertEqual(response_issues("Can you help me?", "Yes"), [])

    def test_flags_short_corrupted_fragments(self):
        self.assertIn("suspicious_word_fragments", response_issues("Make me a game", "Exg) st.ogmelint"))

    def test_accepts_matching_language(self):
        self.assertEqual(response_issues("Can you help me with this code?", "Yes, I can help you with the code and explain each step."), [])

    def test_safe_failure_is_localized(self):
        self.assertIn("Försök igen", safe_failure("sv"))

    def test_detects_short_swedish_and_english_messages(self):
        self.assertEqual(detect_language("gör det"), "sv")
        self.assertEqual(detect_language("make it"), "en")

    def test_flags_short_language_mismatch(self):
        self.assertIn("language_mismatch", response_issues("gör det", "Make it now."))


if __name__ == "__main__":
    unittest.main()

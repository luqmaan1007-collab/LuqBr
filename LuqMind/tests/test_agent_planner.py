import unittest

from luqmind.server import _fallback_agent_decision, _parse_agent_decision


class AgentPlannerTests(unittest.TestCase):
    def test_extracts_json_from_model_prose_and_fences(self):
        value = _parse_agent_decision('Here is the tool call: ```json\n{"tool":"project_list_files","arguments":{},"done":false}\n```')
        self.assertEqual(value["tool"], "project_list_files")
        self.assertEqual(value["arguments"], {})

    def test_invalid_json_returns_none(self):
        self.assertIsNone(_parse_agent_decision("I will create the file now."))

    def test_sound_request_has_safe_fallback(self):
        result = _fallback_agent_decision(
            [{"role": "user", "content": "Make a laser sound effect"}],
            [{"name": "sound_effect_generate"}]
        )
        self.assertEqual(result["tool"], "sound_effect_generate")
        self.assertIn("laser", result["arguments"]["prompt"])

    def test_fallback_does_not_invent_unavailable_tools(self):
        self.assertIsNone(_fallback_agent_decision(
            [{"role": "user", "content": "Make a sound effect"}],
            [{"name": "project_list_files"}]
        ))


if __name__ == "__main__":
    unittest.main()

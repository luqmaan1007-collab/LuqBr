import os
import tempfile
import unittest
from unittest.mock import patch

from luqmind.web_knowledge import enrich_messages, query_language, search_and_remember
from luqmind.wiki_corpus import build_corpus
from luqmind.mesh_learning import read_obj_points

class WikipediaKnowledgeTests(unittest.TestCase):
    def test_detects_wikipedia_language_edition(self):
        self.assertEqual(query_language("Hur fungerar grammatik?"), "sv")
        self.assertEqual(query_language("كيف تعمل اللغة؟"), "ar")
        self.assertEqual(query_language("机器学习"), "zh")

    @patch.dict(os.environ, {"LUQMIND_WEB_SEARCH": "1"})
    @patch("luqmind.web_knowledge.search_and_remember")
    def test_live_research_is_attached_near_latest_user_prompt(self, search):
        search.return_value = [{"title": "Grammar", "url": "https://en.wikipedia.org/wiki/Grammar", "extract": "Grammar studies language structure."}]
        messages = [{"role": "user", "content": "Explain grammar"}]
        enriched = enrich_messages(messages)
        self.assertIn("Explain grammar", enriched[-1]["content"])
        self.assertIn("Wikipedia evidence", enriched[-1]["content"])
        self.assertIn("wikipedia.org", enriched[-1]["content"])

    @patch("luqmind.web_knowledge._get_json")
    def test_search_uses_matching_wikipedia_domain_and_persists(self, request):
        request.side_effect = [
            {"query": {"search": [{"title": "Grammatik"}]}},
            {"query": {"pages": {"1": {"title": "Grammatik", "extract": "Grammatik beskriver språkets struktur."}}}}
        ]
        with tempfile.TemporaryDirectory() as temp:
            previous = os.environ.get("LUQMIND_KNOWLEDGE_PATH")
            os.environ["LUQMIND_KNOWLEDGE_PATH"] = temp + "/knowledge.sqlite3"
            try:
                pages = search_and_remember("grammatik", language="sv")
            finally:
                if previous is None:
                    os.environ.pop("LUQMIND_KNOWLEDGE_PATH", None)
                else:
                    os.environ["LUQMIND_KNOWLEDGE_PATH"] = previous
        self.assertEqual(len(pages), 1)
        self.assertIn("sv.wikipedia.org", pages[0]["url"])
        self.assertIn("sv.wikipedia.org", request.call_args_list[1].args[0])

    @patch("luqmind.wiki_corpus.fetch_topic_pages")
    def test_builds_attributed_multilingual_training_corpus(self, fetch):
        fetch.return_value = [{
            "language": "en", "topic": "grammar", "title": "Grammar",
            "url": "https://en.wikipedia.org/wiki/Grammar", "text": "Grammar is the structure of language."
        }]
        with tempfile.TemporaryDirectory() as temp:
            manifest = build_corpus(temp, languages=("en",), topics=("grammar",))
            target = __import__("pathlib").Path(temp) / "en" / "multilingual.jsonl"
            self.assertTrue(target.is_file())
            self.assertIn("Grammar is the structure", target.read_text(encoding="utf-8"))
            self.assertIn("messages", target.read_text(encoding="utf-8"))
            self.assertEqual(len(manifest), 1)

class MeshLearningDataTests(unittest.TestCase):
    def test_reads_and_normalizes_obj_vertices(self):
        with tempfile.TemporaryDirectory() as temp:
            path = __import__("pathlib").Path(temp) / "triangle.obj"
            path.write_text("v 0 0 0\nv 2 0 0\nv 0 2 0\nf 1 2 3\n", encoding="utf-8")
            points = read_obj_points(path)
        self.assertEqual(len(points), 3)
        self.assertAlmostEqual(sum(point[0] for point in points) / 3, 0.0)
        self.assertAlmostEqual(sum(point[1] for point in points) / 3, 0.0)

if __name__ == "__main__":
    unittest.main()

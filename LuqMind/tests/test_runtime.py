import tempfile
import unittest
from pathlib import Path

from luqmind.memory import MemoryStore
from luqmind.rce import RecursiveConceptEvolution
from luqmind.virtual_space import VirtualParameterSpace

class RuntimeTests(unittest.TestCase):
    def test_virtual_parameter_is_deterministic(self):
        first = VirtualParameterSpace()
        second = VirtualParameterSpace()
        self.assertEqual(first.value(10, 20, 30), second.value(10, 20, 30))
        self.assertGreaterEqual(first.value(10, 20), -1.0)
        self.assertLessEqual(first.value(10, 20), 1.0)

    def test_rce_state_is_normalized(self):
        engine = RecursiveConceptEvolution()
        state = engine.update("gravity relates mass and spacetime")
        self.assertAlmostEqual(sum(value * value for value in state) ** 0.5, 1.0, places=7)

    def test_memory_add_search_delete(self):
        with tempfile.TemporaryDirectory() as directory:
            store = MemoryStore(str(Path(directory) / "memory.sqlite3"))
            memory_id = store.add("LuqMind uses controlled permanent memory")
            self.assertEqual(store.count(), 1)
            self.assertEqual(len(store.list("controlled permanent")), 1)
            self.assertTrue(store.delete(memory_id))
            self.assertEqual(store.count(), 0)

if __name__ == "__main__":
    unittest.main()

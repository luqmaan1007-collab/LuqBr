from zero.engine import RelationalInferenceEngine
from zero.knowledge import KnowledgeStore


def make_engine(tmp_path):
    store = KnowledgeStore(str(tmp_path / "memory.sqlite3"))
    return RelationalInferenceEngine(store), store


def test_learns_and_recalls_fact(tmp_path):
    engine, store = make_engine(tmp_path)
    learned = engine.respond("A robin is a bird")
    assert learned.kind == "learned"
    assert store.count() == 1
    answer = engine.respond("Is a robin a bird?")
    assert answer.kind == "known"
    assert answer.text.startswith("Yes")


def test_transitive_is_a_inference(tmp_path):
    engine, _ = make_engine(tmp_path)
    engine.respond("A robin is a songbird")
    engine.respond("A songbird is a bird")
    answer = engine.respond("Is a robin a bird?")
    assert answer.kind == "inference"
    assert "relationship chain" in answer.text


def test_explicit_negative_fact(tmp_path):
    engine, _ = make_engine(tmp_path)
    engine.respond("A penguin cannot fly")
    answer = engine.respond("Can a penguin fly?")
    assert answer.kind == "known"
    assert answer.text.startswith("No")


def test_conflicting_facts_are_not_silently_resolved(tmp_path):
    engine, _ = make_engine(tmp_path)
    engine.respond("A penguin can fly")
    engine.respond("A penguin cannot fly")
    answer = engine.respond("Can a penguin fly?")
    assert answer.kind == "conflict"


def test_memory_persists_between_store_instances(tmp_path):
    path = str(tmp_path / "memory.sqlite3")
    first = KnowledgeStore(path)
    first.add(__import__("zero.knowledge", fromlist=["Fact"]).Fact("earth", "is_a", "planet"))
    second = KnowledgeStore(path)
    assert second.count() == 1

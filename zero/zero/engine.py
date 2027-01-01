from __future__ import annotations

import re
from dataclasses import dataclass

from .knowledge import Fact, KnowledgeStore


@dataclass(frozen=True)
class EngineResult:
    text: str
    kind: str
    evidence: tuple[str, ...] = ()


class RelationalInferenceEngine:
    def __init__(self, store: KnowledgeStore) -> None:
        self.store = store

    @staticmethod
    def _clean(value: str) -> str:
        return re.sub(r"\s+", " ", value.strip(" .?!,;:'\"").lower()).strip()

    @classmethod
    def _concept(cls, value: str) -> str:
        normalized = cls._clean(value)
        for article in ("a ", "an ", "the "):
            if normalized.startswith(article):
                return normalized[len(article):]
        return normalized

    def _parse_statement(self, message: str) -> Fact | None:
        text = self._clean(message)
        patterns = [
            (r"^(.+?) is not a[n]? (.+)$", "is_a", False),
            (r"^(.+?) cannot (.+)$", "can", False),
            (r"^(.+?) does not have (.+)$", "has", False),
            (r"^(.+?) is a[n]? (.+)$", "is_a", True),
            (r"^(.+?) can (.+)$", "can", True),
            (r"^(.+?) has (.+)$", "has", True),
        ]
        for pattern, predicate, polarity in patterns:
            match = re.match(pattern, text)
            if match:
                subject, obj = (self._concept(part) for part in match.groups())
                if subject and obj and len(subject) <= 120 and len(obj) <= 120:
                    return Fact(subject, predicate, obj, polarity, "conversation", 1.0)
        return None

    def _is_a_path(self, subject: str, target: str) -> tuple[bool, list[str]]:
        if subject == target:
            return True, [f"{subject} is the same concept as {target}"]
        queue: list[tuple[str, list[str]]] = [(subject, [])]
        visited = {subject}
        steps = 0
        while queue and steps < 500:
            current, path = queue.pop(0)
            steps += 1
            for fact in self.store.matching(subject=current, predicate="is_a", polarity=True):
                next_node = fact.object
                evidence = path + [f"{fact.subject} is a {fact.object}"]
                if next_node == target:
                    return True, evidence
                if next_node not in visited:
                    visited.add(next_node)
                    queue.append((next_node, evidence))
        return False, []

    def _answer_yes_no(self, subject: str, predicate: str, obj: str) -> EngineResult:
        positives = self.store.matching(subject, predicate, obj, True)
        negatives = self.store.matching(subject, predicate, obj, False)
        if predicate == "is_a" and not positives and not negatives:
            inferred, path = self._is_a_path(subject, obj)
            if inferred:
                return EngineResult(f"Yes. {subject} is a {obj}, based on the stored relationship chain.", "inference", tuple(path))
        positive_phrase = {
            "is_a": f"is a {obj}",
            "can": f"can {obj}",
            "has": f"has {obj}",
        }[predicate]
        negative_phrase = {
            "is_a": f"is not a {obj}",
            "can": f"cannot {obj}",
            "has": f"does not have {obj}",
        }[predicate]
        if positives and negatives:
            return EngineResult(
                f"I found conflicting evidence: one record says {subject} {positive_phrase}, while another says {subject} {negative_phrase}. I cannot choose between them yet.",
                "conflict",
                (f"Positive record: {positives[0].source}", f"Negative record: {negatives[0].source}"),
            )
        if positives:
            return EngineResult(f"Yes. I have a stored fact that {subject} {positive_phrase}.", "known", (positives[0].source,))
        if negatives:
            return EngineResult(f"No. I have a stored fact that {subject} {negative_phrase}.", "known", (negatives[0].source,))
        return EngineResult(
            f"I do not know whether {subject} {positive_phrase} yet. You can teach me a fact and I will store it.",
            "unknown",
        )

    def respond(self, message: str) -> EngineResult:
        text = message.strip()
        if not text:
            return EngineResult("Please enter a message.", "empty")

        fact = self._parse_statement(text)
        if fact:
            self.store.add(fact)
            verb = {"is_a": "is a", "can": "can", "has": "has"}[fact.predicate]
            if not fact.polarity:
                verb = {"is_a": "is not a", "can": "cannot", "has": "does not have"}[fact.predicate]
            return EngineResult(
                f"Learned and saved: {fact.subject} {verb} {fact.object}.",
                "learned",
                ("Stored as an explicit conversational fact.",),
            )

        normalized = self._clean(text)
        if normalized.startswith("is "):
            remainder = normalized[3:]
            for delimiter in (" a ", " an "):
                if delimiter in remainder:
                    subject, obj = remainder.rsplit(delimiter, 1)
                    return self._answer_yes_no(self._concept(subject), "is_a", self._concept(obj))
        if normalized.startswith("can "):
            remainder = normalized[4:]
            if " " in remainder:
                subject, obj = remainder.rsplit(" ", 1)
                return self._answer_yes_no(self._concept(subject), "can", self._concept(obj))
        if normalized.startswith("does ") and " have " in normalized:
            subject, obj = normalized[5:].split(" have ", 1)
            return self._answer_yes_no(self._concept(subject), "has", self._concept(obj))

        match = re.match(r"^(?:what is|what's) (.+)$", normalized)
        if match:
            subject = self._concept(match.group(1))
            facts = self.store.matching(subject=subject)
            if facts:
                descriptions = [
                    f"{fact.predicate.replace('_', ' ')} {fact.object}"
                    if fact.polarity
                    else f"not {fact.predicate.replace('_', ' ')} {fact.object}"
                    for fact in facts[:8]
                ]
                return EngineResult(
                    f"Here is what I currently know about {subject}: " + "; ".join(descriptions) + ".",
                    "recall",
                    tuple(f"{fact.source} (confidence {fact.confidence:.2f})" for fact in facts[:8]),
                )
            return EngineResult(f"I do not have stored knowledge about {subject} yet.", "unknown")

        if normalized in {"hello", "hi", "hey", "hello zero"}:
            return EngineResult(
                "Hello. I am ZERO, an experimental relational inference system. Teach me facts or ask questions about relationships I know.",
                "greeting",
            )

        if normalized in {"help", "what can you do"}:
            return EngineResult(
                "I can store simple facts such as 'a robin is a bird', 'a bird has wings', and 'a bird can fly'. Then ask 'is a robin a bird?', 'does a bird have wings?', or 'what is a bird?'. My current reasoning is symbolic and limited, not a pretrained language model.",
                "help",
            )

        return EngineResult(
            "I cannot interpret that yet. I am a small experimental reasoning engine, not a general language model. Try teaching me a fact like 'a robin is a bird' or ask 'is a robin a bird?'.",
            "unsupported",
        )

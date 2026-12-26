from .api import OpenAICompatibleClient
from .memory import MemoryStore
from .rce import RecursiveConceptEvolution
from .virtual_space import VirtualParameterSpace

class LuqMindAgent:
    def __init__(self, config):
        self.config = config
        self.memory = MemoryStore(config.memory_path)
        self.parameters = VirtualParameterSpace()
        self.learning = RecursiveConceptEvolution()
        self.client = OpenAICompatibleClient(config)
        self.messages = [{"role": "system", "content": (
            "You are LuqMind, an assistant operating through the LuqMind V1 agent runtime. "
            "Be accurate about uncertainty. Do not claim to have reached the 4-trillion-parameter research target or the 2-trillion-token training target. "
            "The VPM and RCE components are experimental research modules. "
            "Always reply in the same natural language as the latest user message. Detect the language from that message and keep it for the entire reply; never switch languages randomly, never mix languages unless the user does, and do not infer language from earlier training examples. If the user writes Swedish, answer Swedish; if English, answer English."
        )}]

    def remember(self, text):
        memory_id = self.memory.add(text)
        self.learning.update(text)
        return memory_id

    def ask(self, text):
        memories = self.memory.list(text, limit=8)
        context = ""
        if memories:
            context = "Relevant user-approved memory:\n" + "\n".join(
                "- " + item["content"] for item in memories
            )
        user_content = text if not context else context + "\n\nUser message: " + text
        self.messages.append({"role": "user", "content": user_content})
        try:
            answer = self.client.chat(self.messages)
        except Exception:
            self.messages.pop()
            raise
        self.messages.append({"role": "assistant", "content": answer})
        if len(self.messages) > 25:
            self.messages = [self.messages[0]] + self.messages[-24:]
        return answer

    def clear_context(self):
        self.messages = self.messages[:1]

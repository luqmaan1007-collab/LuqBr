from zero.model import SYSTEM_PROMPT, build_messages


def test_build_messages_adds_system_prompt_and_current_message():
    messages = build_messages("Explain gravity")
    assert messages[0] == {"role": "system", "content": SYSTEM_PROMPT}
    assert messages[-1] == {"role": "user", "content": "Explain gravity"}


def test_build_messages_keeps_recent_conversation():
    history = [{"role": "user", "content": "Hi"}, {"role": "assistant", "content": "Hello"}]
    messages = build_messages("What did I say?", history)
    assert messages[1:] == history + [{"role": "user", "content": "What did I say?"}]


def test_build_messages_limits_history_to_twenty_items():
    history = [{"role": "user", "content": str(index)} for index in range(25)]
    messages = build_messages("latest", history)
    assert len(messages) == 22
    assert messages[1]["content"] == "5"

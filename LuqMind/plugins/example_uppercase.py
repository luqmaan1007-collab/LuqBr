PLUGIN = {
    "name": "example_uppercase",
    "description": "Example LuqMind plugin: uppercase text and return a structured result.",
    "inputSchema": {
        "type": "object",
        "properties": {
            "text": {"type": "string", "minLength": 1, "maxLength": 4000}
        },
        "required": ["text"],
        "additionalProperties": False
    }
}

def run(arguments, context):
    text = arguments.get("text")
    if not isinstance(text, str) or not text.strip() or len(text) > 4000:
        raise ValueError("text must contain 1 to 4000 characters")
    return {"text": text.upper(), "workspace": context["workspace"]}

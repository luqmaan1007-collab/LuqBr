import re

_WORDS = {
    "en": {"the", "and", "you", "your", "this", "that", "is", "are", "to", "of", "for", "with", "can", "will", "not", "it", "in", "on", "from", "what", "how", "when", "please", "make", "build", "fix", "why", "hi", "hello", "thanks", "want", "need", "create", "write"},
    "sv": {"och", "att", "det", "du", "din", "ditt", "den", "är", "som", "för", "med", "kan", "inte", "jag", "vi", "på", "av", "till", "hur", "vad", "när", "ska", "gör", "vill", "varför", "snälla", "hej", "tack", "skapa", "skriv"},
    "es": {"el", "la", "los", "las", "y", "que", "de", "para", "con", "es", "son", "una", "un", "por", "como", "puede", "quiero", "hola"},
    "fr": {"le", "la", "les", "et", "est", "de", "des", "pour", "avec", "vous", "je", "tu", "une", "un", "que", "comment", "pas"},
    "de": {"der", "die", "das", "und", "ist", "mit", "für", "nicht", "ich", "du", "sie", "ein", "eine", "wie", "was", "kann"},
    "pt": {"o", "a", "os", "as", "e", "de", "que", "para", "com", "uma", "um", "não", "você", "como", "está"},
    "it": {"il", "lo", "la", "gli", "le", "e", "che", "di", "per", "con", "sono", "una", "un", "come", "non"},
    "nl": {"de", "het", "een", "en", "is", "van", "voor", "met", "niet", "je", "jij", "dat", "hoe", "wat", "kan"},
}

_COMMON_LONG_WORDS = {
    "independent", "services", "controllers", "program", "variation", "short", "slightly",
    "generated", "generation", "generating", "generator", "geometric", "language",
    "response", "analysis", "accurate", "project", "functions", "interface",
    "components", "features", "automatic", "validation", "coherent", "reliable",
    "corrupted", "different", "available", "multiple", "frontend", "backend",
    "architecture", "application", "computer", "training", "dataset", "assistant",
    "explain", "development", "hardware", "software", "information", "questions",
    "knowledge", "learning", "examples", "variables", "classes", "methods",
    "networks", "database", "security", "important", "possible", "currently",
    "supported", "requests", "process", "creating", "created", "texture",
    "geometry", "material", "photorealistic", "performance", "configuration",
    "conversation", "conversations", "understand", "understanding", "correctly",
    "correction", "reviewing", "reviewer", "languages", "characters",
    "punctuation", "sentences", "paragraph", "paragraphs", "documentation",
    "command", "commands", "terminal", "repository", "repositories", "functionality",
    "reasoning", "calculation", "calculations", "statistical", "statistics",
    "spreadsheet", "spreadsheets", "numerical", "numeric", "measurements",
    "swedish", "english", "translate", "translation", "multilingual",
    "utveckling", "språket", "språk", "funktioner", "programmering",
    "gränssnitt", "inställningar", "meddelanden", "kontrollera", "kontrollerar",
    "automatiskt", "tillförlitlig", "tillförlitligt", "korrigerade", "korrigera",
    "förbättra", "förbättring", "fungerande", "applikation", "applikationen",
    "utdata", "inmatning", "beräkningar", "statistik", "datamängd", "modeller",
    "träning", "språkmodell", "programvara", "maskinvara", "säkerhet",
}
_SAFE_FAILURE = {
    "en": "I couldn't verify a reliable response, so I won't send a potentially corrupted answer. Please try again.",
    "sv": "Jag kunde inte verifiera ett tillförlitligt svar, så jag skickar inte ett potentiellt skadat svar. Försök igen.",
    "es": "No pude verificar una respuesta fiable, así que no enviaré una respuesta posiblemente dañada. Inténtalo de nuevo.",
    "fr": "Je n'ai pas pu vérifier une réponse fiable ; je préfère ne pas envoyer un texte potentiellement corrompu. Réessayez.",
    "de": "Ich konnte keine zuverlässige Antwort prüfen und sende deshalb keine möglicherweise beschädigte Antwort. Bitte versuche es erneut.",
    "pt": "Não consegui verificar uma resposta confiável, então não vou enviar uma resposta possivelmente corrompida. Tente novamente.",
    "it": "Non sono riuscito a verificare una risposta affidabile, quindi non invierò un testo potenzialmente corrotto. Riprova.",
    "nl": "Ik kon geen betrouwbaar antwoord controleren en stuur daarom geen mogelijk beschadigd antwoord. Probeer het opnieuw.",
}


def detect_language(text):
    value = str(text or "").lower()
    words = re.findall(r"[^\W_]+", value, flags=re.UNICODE)
    if not words:
        return None
    if re.search(r"[åäö]", value):
        return "sv"
    scores = {language: sum(word in vocabulary for word in words) for language, vocabulary in _WORDS.items()}
    ranked = sorted(scores.items(), key=lambda item: item[1], reverse=True)
    if ranked[0][1] == 0 or ranked[0][1] == ranked[1][1]:
        return None
    if len(words) <= 3:
        return ranked[0][0]
    if ranked[0][1] < 2 or ranked[0][1] / len(words) < 0.06:
        return None
    return ranked[0][0]


def greeting_response(user_text):
    value = re.sub(r"[.!?,\\s]+", " ", str(user_text or "").casefold()).strip()
    greetings = {"hi", "hello", "hey", "hiya", "howdy", "hej", "hallå", "tjena", "hola", "bonjour", "hallo", "ciao"}
    if value not in greetings:
        return None
    return "Hej! Hur kan jag hjälpa dig?" if detect_language(user_text) == "sv" else "Hi! How can I help?"


def response_issues(user_text, answer):
    answer = str(answer or "")
    issues = []
    if not answer.strip():
        issues.append("empty_response")
        return issues
    prompt_words = re.findall(r"\b[\w-]+\b", str(user_text or ""))
    answer_words = re.findall(r"\b[\w-]+\b", answer.strip())
    accepted_short = {"yes", "no", "ok", "okay", "sure", "thanks", "thanks!", "ja", "nej", "okej", "tack"}
    if len(prompt_words) >= 3 and len(answer_words) == 1 and answer.strip().casefold().strip(".,!?") not in accepted_short:
        issues.append("nonresponsive_single_word")
    if "\ufffd" in answer or "\x00" in answer or re.search(r"[\x01-\x08\x0b\x0c\x0e-\x1f]", answer):
        issues.append("invalid_characters")
    if answer.count("(") != answer.count(")") or answer.count("[") != answer.count("]") or answer.count("{") != answer.count("}"):
        issues.append("suspicious_word_fragments")
    if re.search(r"(?:Ã.|Â.|â€™|â€œ|â€|ï¿½)", answer):
        issues.append("mojibake")
    visible = [character for character in answer if not character.isspace()]
    if len(visible) >= 30:
        printable = sum(character.isprintable() for character in visible)
        alphanumeric = sum(character.isalnum() for character in visible)
        if printable / len(visible) < 0.98 or alphanumeric / len(visible) < 0.18:
            issues.append("corrupted_text_shape")
    prose = re.sub(r"(?s)```.*?```|https?://\S+", " ", answer)
    prose_words = re.findall(r"\b[\w-]+\b", prose.lower())
    words = prose_words
    if 2 <= len(prose_words) <= 12 and not code_blocks(answer):
        vowel_words = sum(bool(re.search(r"[aeiouyåäö]", word)) for word in prose_words)
        if vowel_words / len(prose_words) <= 0.5:
            issues.append("suspicious_word_fragments")
    if re.search(r"\b(?:from\s+for|for\s+from|for\s+for|to\s+to|the\s+the|and\s+and|but\s+but|of\s+of|with\s+with|on\s+on|in\s+in|is\s+is|are\s+are)\b", prose.lower()):
        issues.append("broken_function_word_sequence")
    if len(words) >= 20:
        counts = {}
        for word in words:
            counts[word] = counts.get(word, 0) + 1
        if max(counts.values(), default=0) >= max(9, int(len(words) * 0.35)):
            issues.append("excessive_repetition")
    answer_language = detect_language(prose)
    long_unusual = [word for word in prose_words if len(word) >= 8 and word not in _COMMON_LONG_WORDS]
    if answer_language in {"en", "sv"} and len(prose_words) >= 30 and len(long_unusual) >= 4 and len(long_unusual) / len(prose_words) > 0.12:
        issues.append("suspicious_word_fragments")
    source_language = detect_language(user_text)
    answer_language = detect_language(prose)
    if source_language and answer_language and source_language != answer_language:
        issues.append("language_mismatch")
    if source_language in {"en", "sv"} and answer_language is None and len(prose_words) >= 8:
        unknown_long_words = [word for word in prose_words if len(word) >= 6 and word not in _COMMON_LONG_WORDS and not word.isdigit()]
        if len(unknown_long_words) >= 4 and len(unknown_long_words) / len(prose_words) >= 0.18:
            issues.append("unintelligible_language_output")
    return issues


def code_blocks(text):
    return re.findall(r"```[^\n]*\n.*?\n```", str(text), flags=re.DOTALL)


def safe_failure(language):
    return _SAFE_FAILURE.get(language, _SAFE_FAILURE["en"])

import re

_WORDS = {
    "en": {"the", "and", "you", "your", "this", "that", "is", "are", "to", "of", "for", "with", "can", "will", "not", "it", "in", "on", "from", "what", "how", "when"},
    "sv": {"och", "att", "det", "du", "din", "ditt", "den", "är", "som", "för", "med", "kan", "inte", "jag", "vi", "på", "av", "till", "hur", "vad", "när", "ska"},
    "es": {"el", "la", "los", "las", "y", "que", "de", "para", "con", "es", "son", "una", "un", "por", "como", "puede", "quiero", "hola"},
    "fr": {"le", "la", "les", "et", "est", "de", "des", "pour", "avec", "vous", "je", "tu", "une", "un", "que", "comment", "pas"},
    "de": {"der", "die", "das", "und", "ist", "mit", "für", "nicht", "ich", "du", "sie", "ein", "eine", "wie", "was", "kann"},
    "pt": {"o", "a", "os", "as", "e", "de", "que", "para", "com", "uma", "um", "não", "você", "como", "está"},
    "it": {"il", "lo", "la", "gli", "le", "e", "che", "di", "per", "con", "sono", "una", "un", "come", "non"},
    "nl": {"de", "het", "een", "en", "is", "van", "voor", "met", "niet", "je", "jij", "dat", "hoe", "wat", "kan"},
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
    words = re.findall(r"[a-zA-ZÀ-ÿ]+", str(text).lower())
    if len(words) < 4:
        return None
    scores = {language: sum(word in vocabulary for word in words) for language, vocabulary in _WORDS.items()}
    ranked = sorted(scores.items(), key=lambda item: item[1], reverse=True)
    if ranked[0][1] < 2 or ranked[0][1] == ranked[1][1]:
        return None
    if ranked[0][1] / max(1, len(words)) < 0.06:
        return None
    return ranked[0][0]


def response_issues(user_text, answer):
    answer = str(answer or "")
    issues = []
    if not answer.strip():
        issues.append("empty_response")
        return issues
    if "\ufffd" in answer or "\x00" in answer or re.search(r"[\x01-\x08\x0b\x0c\x0e-\x1f]", answer):
        issues.append("invalid_characters")
    if re.search(r"(?:Ã.|Â.|â€™|â€œ|â€|ï¿½)", answer):
        issues.append("mojibake")
    words = re.findall(r"\b[\w'-]+\b", answer.lower())
    if len(words) >= 20:
        counts = {}
        for word in words:
            counts[word] = counts.get(word, 0) + 1
        if max(counts.values(), default=0) >= max(9, int(len(words) * 0.35)):
            issues.append("excessive_repetition")
    source_language = detect_language(user_text)
    answer_language = detect_language(answer)
    if source_language and answer_language and source_language != answer_language:
        issues.append("language_mismatch")
    return issues


def code_blocks(text):
    return re.findall(r"```[^\n]*\n.*?\n```", str(text), flags=re.DOTALL)


def safe_failure(language):
    return _SAFE_FAILURE.get(language, _SAFE_FAILURE["en"])

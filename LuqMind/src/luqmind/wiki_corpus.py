import argparse
import email.utils
import json
import random
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

USER_AGENT = "LuqMind/1.2 (https://github.com/luqmaan1007-collab/LuqBr; contact via GitHub issues)"
DEFAULT_LANGUAGES = ("en", "sv", "es", "fr", "de", "pt", "it", "nl", "ar", "zh")
DEFAULT_TOPICS = ("grammar", "syntax", "language", "linguistics", "morphology", "phonology", "semantics", "writing_system")
LOCALIZED_TOPICS = {
    "sv": {"grammar": "grammatik", "syntax": "syntax", "language": "språk", "linguistics": "lingvistik", "morphology": "morfologi", "phonology": "fonologi", "semantics": "semantik", "writing_system": "skriftsystem"},
    "es": {"grammar": "gramática", "syntax": "sintaxis", "language": "lenguaje", "linguistics": "lingüística", "morphology": "morfología", "phonology": "fonología", "semantics": "semántica", "writing_system": "sistema de escritura"},
    "fr": {"grammar": "grammaire", "syntax": "syntaxe", "language": "langue", "linguistics": "linguistique", "morphology": "morphologie", "phonology": "phonologie", "semantics": "sémantique", "writing_system": "système d'écriture"},
    "de": {"grammar": "Grammatik", "syntax": "Syntax", "language": "Sprache", "linguistics": "Linguistik", "morphology": "Morphologie", "phonology": "Phonologie", "semantics": "Semantik", "writing_system": "Schriftsystem"},
    "pt": {"grammar": "gramática", "syntax": "sintaxe", "language": "linguagem", "linguistics": "linguística", "morphology": "morfologia", "phonology": "fonologia", "semantics": "semântica", "writing_system": "sistema de escrita"},
    "it": {"grammar": "grammatica", "syntax": "sintassi", "language": "linguaggio", "linguistics": "linguistica", "morphology": "morfologia", "phonology": "fonologia", "semantics": "semantica", "writing_system": "sistema di scrittura"},
    "nl": {"grammar": "grammatica", "syntax": "syntaxis", "language": "taal", "linguistics": "taalkunde", "morphology": "morfologie", "phonology": "fonologie", "semantics": "semantiek", "writing_system": "schriftsysteem"},
    "ar": {"grammar": "قواعد اللغة", "syntax": "النحو", "language": "لغة", "linguistics": "علم اللغة", "morphology": "الصرف", "phonology": "علم الأصوات", "semantics": "علم الدلالة", "writing_system": "نظام الكتابة"},
    "zh": {"grammar": "语法", "syntax": "句法", "language": "语言", "linguistics": "语言学", "morphology": "形态学", "phonology": "音系学", "semantics": "语义学", "writing_system": "文字系统"},
}
LANGUAGE_NAMES = {
    "en": "English", "sv": "Swedish", "es": "Spanish", "fr": "French",
    "de": "German", "pt": "Portuguese", "it": "Italian", "nl": "Dutch",
    "ar": "Arabic", "zh": "Chinese",
}
PROMPTS = {
    "en": ("Explain {title} clearly and accurately. Give a short definition and important details.",
          "You are LuqMind. Answer naturally and grammatically in English. Keep the user's language. Do not invent facts."),
    "sv": ("Förklara {title} tydligt och korrekt. Ge en kort definition och viktiga detaljer.",
          "Du är LuqMind. Svara naturligt och grammatiskt på svenska. Behåll användarens språk och hitta inte på fakta."),
    "es": ("Explica {title} de forma clara y precisa. Da una definición breve y los detalles importantes.",
          "Eres LuqMind. Responde de forma natural y gramatical en español. Mantén el idioma del usuario y no inventes datos."),
    "fr": ("Explique {title} clairement et avec précision. Donne une courte définition et les détails importants.",
          "Tu es LuqMind. Réponds naturellement et correctement en français. Garde la langue de l'utilisateur et n'invente pas de faits."),
    "de": ("Erkläre {title} klar und korrekt. Gib eine kurze Definition und die wichtigsten Einzelheiten.",
          "Du bist LuqMind. Antworte natürlich und grammatikalisch korrekt auf Deutsch. Behalte die Sprache des Nutzers bei und erfinde keine Fakten."),
    "pt": ("Explique {title} de forma clara e precisa. Dê uma definição breve e os detalhes importantes.",
          "Você é LuqMind. Responda de forma natural e gramatical em português. Mantenha o idioma do usuário e não invente fatos."),
    "it": ("Spiega {title} in modo chiaro e accurato. Fornisci una breve definizione e i dettagli importanti.",
          "Sei LuqMind. Rispondi in italiano in modo naturale e grammaticalmente corretto. Mantieni la lingua dell'utente e non inventare fatti."),
    "nl": ("Leg {title} duidelijk en nauwkeurig uit. Geef een korte definitie en de belangrijkste details.",
          "Je bent LuqMind. Antwoord natuurlijk en grammaticaal correct in het Nederlands. Behoud de taal van de gebruiker en verzin geen feiten."),
    "ar": ("اشرح {title} بوضوح ودقة. قدّم تعريفًا موجزًا والتفاصيل المهمة.",
          "أنت LuqMind. أجب باللغة العربية بصورة طبيعية وسليمة نحويًا. حافظ على لغة المستخدم ولا تختلق الحقائق."),
    "zh": ("请清楚准确地解释{title}。给出简短定义和重要细节。",
          "你是 LuqMind。请使用自然、通顺的中文回答。保持用户使用的语言，不要编造事实。"),
}
_LAST_REQUEST_AT = 0.0
_MIN_REQUEST_INTERVAL = 2.0

def _request_json(url, attempts=7):
    global _LAST_REQUEST_AT
    for attempt in range(attempts):
        wait = _MIN_REQUEST_INTERVAL - (time.monotonic() - _LAST_REQUEST_AT)
        if wait > 0:
            time.sleep(wait)
        request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
        try:
            with urllib.request.urlopen(request, timeout=45) as response:
                _LAST_REQUEST_AT = time.monotonic()
                payload = json.loads(response.read(8_000_000).decode("utf-8"))
                if payload.get("error", {}).get("code") == "maxlag":
                    raise RuntimeError("Wikimedia maxlag: " + payload["error"].get("info", "busy"))
                return payload
        except urllib.error.HTTPError as exc:
            _LAST_REQUEST_AT = time.monotonic()
            if exc.code not in {429, 503} or attempt == attempts - 1:
                raise
            retry_after = exc.headers.get("Retry-After")
            try:
                delay = float(retry_after) if retry_after else min(30.0 * (2 ** attempt), 900.0)
            except ValueError:
                parsed = email.utils.parsedate_to_datetime(retry_after)
                delay = max(30.0, parsed.timestamp() - time.time())
            delay = min(max(delay, 30.0), 900.0)
            print(json.dumps({"event": "wikipedia_rate_limited", "retry_after_seconds": delay, "attempt": attempt + 1}), flush=True)
            time.sleep(delay + random.uniform(0, min(5.0, delay * 0.1)))
        except (urllib.error.URLError, TimeoutError) as exc:
            if attempt == attempts - 1:
                raise
            time.sleep(min(10.0 * (2 ** attempt), 300.0))
        except RuntimeError as exc:
            if "maxlag" not in str(exc) or attempt == attempts - 1:
                raise
            time.sleep(min(30.0 * (2 ** attempt), 900.0))
    raise RuntimeError("Wikipedia request retries exhausted")

def fetch_topic_pages(language, topic, limit=1):
    if not re.fullmatch(r"[a-z]{2,3}", language):
        raise ValueError("Wikipedia language must be a short language code.")
    endpoint = f"https://{language}.wikipedia.org/w/api.php?"
    search_url = endpoint + urllib.parse.urlencode({
        "action": "query", "list": "search", "srsearch": topic,
        "srlimit": max(1, min(int(limit), 5)), "format": "json", "utf8": 1, "maxlag": 5
    })
    results = _request_json(search_url).get("query", {}).get("search", [])
    titles = list(dict.fromkeys(str(item.get("title", "")).strip() for item in results if item.get("title")))
    if not titles:
        return []
    extract_url = endpoint + urllib.parse.urlencode({
        "action": "query", "prop": "extracts", "exintro": 1, "explaintext": 1,
        "redirects": 1, "titles": "|".join(titles), "format": "json", "maxlag": 5
    })
    page_data = _request_json(extract_url).get("query", {}).get("pages", {})
    pages = []
    for item in page_data.values():
        title = str(item.get("title", "")).strip()
        extract = str(item.get("extract", "")).strip()
        if not title or not extract:
            continue
        pages.append({
            "language": language, "topic": topic, "title": title,
            "url": f"https://{language}.wikipedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_")),
            "text": extract[:12000]
        })
    return pages

def build_corpus(output_dir, languages=DEFAULT_LANGUAGES, topics=DEFAULT_TOPICS, pages_per_topic=1):
    root = Path(output_dir)
    root.mkdir(parents=True, exist_ok=True)
    manifest = []
    missing_languages = []
    for language in languages:
        pages = {}
        cache_dir = root / ".cache" / language
        cache_dir.mkdir(parents=True, exist_ok=True)
        for topic in topics:
            cache_file = cache_dir / (topic + ".json")
            try:
                if cache_file.is_file():
                    cached = json.loads(cache_file.read_text(encoding="utf-8"))
                    fetched = cached if isinstance(cached, list) else []
                else:
                    localized_topic = LOCALIZED_TOPICS.get(language, {}).get(topic, topic)
                    fetched = fetch_topic_pages(language, localized_topic, pages_per_topic)
                    cache_file.write_text(json.dumps(fetched, ensure_ascii=False), encoding="utf-8")
                for page in fetched:
                    page["topic"] = topic
                    pages[page["url"]] = page
            except Exception as exc:
                print(json.dumps({"language": language, "topic": topic, "warning": str(exc)[:240]}), flush=True)
        if len(pages) < min(4, len(topics)):
            missing_languages.append(language)
            print(json.dumps({"language": language, "warning": "insufficient article coverage", "articles": len(pages)}), flush=True)
            continue
        target = root / language / "multilingual.jsonl"
        target.parent.mkdir(parents=True, exist_ok=True)
        records = []
        prompt_template, system_prompt = PROMPTS.get(language, PROMPTS["en"])
        language_name = LANGUAGE_NAMES.get(language, language)
        for page in pages.values():
            prompt = prompt_template.format(title=page["title"])
            records.append({"messages": [
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": prompt},
                {"role": "assistant", "content": page["text"] + f"\nSource: {page['url']}"}
            ]})
            manifest.append({key: page[key] for key in ("language", "topic", "title", "url")})
        target.write_text("\n".join(json.dumps(record, ensure_ascii=False) for record in records) + "\n", encoding="utf-8")
        print(json.dumps({"language": language, "language_name": language_name, "articles": len(pages), "training_examples": len(records), "bytes": target.stat().st_size}), flush=True)
    manifest_path = root / "sources.json"
    manifest_path.write_text(json.dumps({
        "source": "Wikipedia via the public MediaWiki Action API",
        "attribution": "Retain article attribution and comply with each page's applicable CC BY-SA/GFDL license.",
        "articles": manifest
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if missing_languages:
        raise SystemExit("Multilingual coverage is incomplete for: " + ", ".join(missing_languages) + ". Refusing to train a falsely multilingual checkpoint.")
    if not manifest:
        raise SystemExit("Wikipedia returned no training articles; refusing to train on an empty corpus.")
    return manifest

def main():
    parser = argparse.ArgumentParser(description="Build a multilingual LuqMind training corpus from Wikipedia.")
    parser.add_argument("--output-dir", default="data/wikipedia")
    parser.add_argument("--languages", default=",".join(DEFAULT_LANGUAGES))
    parser.add_argument("--topics", default=",".join(DEFAULT_TOPICS))
    parser.add_argument("--pages-per-topic", type=int, default=3)
    args = parser.parse_args()
    languages = tuple(item.strip().lower() for item in args.languages.split(",") if item.strip())
    topics = tuple(item.strip() for item in args.topics.split(",") if item.strip())
    if not languages or not topics or not 1 <= args.pages_per_topic <= 5:
        raise SystemExit("Provide languages, topics and pages-per-topic between 1 and 5.")
    build_corpus(args.output_dir, languages, topics, args.pages_per_topic)

if __name__ == "__main__":
    main()

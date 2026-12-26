import argparse
import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

USER_AGENT = "LuqMind/1.0 (Wikipedia training corpus; educational research)"
DEFAULT_LANGUAGES = ("en", "sv", "es", "fr", "de", "pt", "it", "nl", "ar", "zh")
DEFAULT_TOPICS = ("grammar", "syntax", "language", "linguistics")
LOCALIZED_TOPICS = {
    "sv": {"grammar": "grammatik", "syntax": "syntax", "language": "språk", "linguistics": "lingvistik"},
    "es": {"grammar": "gramática", "syntax": "sintaxis", "language": "lenguaje", "linguistics": "lingüística"},
    "fr": {"grammar": "grammaire", "syntax": "syntaxe", "language": "langue", "linguistics": "linguistique"},
    "de": {"grammar": "Grammatik", "syntax": "Syntax", "language": "Sprache", "linguistics": "Linguistik"},
    "pt": {"grammar": "gramática", "syntax": "sintaxe", "language": "linguagem", "linguistics": "linguística"},
    "it": {"grammar": "grammatica", "syntax": "sintassi", "language": "linguaggio", "linguistics": "linguistica"},
    "nl": {"grammar": "grammatica", "syntax": "syntaxis", "language": "taal", "linguistics": "taalkunde"},
    "ar": {"grammar": "قواعد اللغة", "syntax": "النحو", "language": "لغة", "linguistics": "علم اللغة"},
    "zh": {"grammar": "语法", "syntax": "句法", "language": "语言", "linguistics": "语言学"},
}

def _request_json(url):
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    with urllib.request.urlopen(request, timeout=20) as response:
        return json.loads(response.read(4_000_000).decode("utf-8"))

def fetch_topic_pages(language, topic, limit=1):
    if not re.fullmatch(r"[a-z]{2,3}", language):
        raise ValueError("Wikipedia language must be a short language code.")
    endpoint = f"https://{language}.wikipedia.org/w/api.php?"
    search_url = endpoint + urllib.parse.urlencode({
        "action": "query", "list": "search", "srsearch": topic,
        "srlimit": max(1, min(int(limit), 5)), "format": "json", "utf8": 1
    })
    results = _request_json(search_url).get("query", {}).get("search", [])
    pages = []
    for item in results[:limit]:
        title = str(item.get("title", "")).strip()
        if not title:
            continue
        extract_url = endpoint + urllib.parse.urlencode({
            "action": "query", "prop": "extracts", "exintro": 1,
            "explaintext": 1, "redirects": 1, "titles": title, "format": "json"
        })
        page_data = _request_json(extract_url).get("query", {}).get("pages", {})
        extract = next(iter(page_data.values()), {}).get("extract", "").strip()
        if not extract:
            continue
        pages.append({
            "language": language,
            "topic": topic,
            "title": title,
            "url": f"https://{language}.wikipedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_")),
            "text": extract[:12000]
        })
        time.sleep(0.08)
    return pages

def build_corpus(output_dir, languages=DEFAULT_LANGUAGES, topics=DEFAULT_TOPICS, pages_per_topic=1):
    root = Path(output_dir)
    root.mkdir(parents=True, exist_ok=True)
    manifest = []
    for language in languages:
        pages = {}
        for topic in topics:
            try:
                localized_topic = LOCALIZED_TOPICS.get(language, {}).get(topic, topic)
                for page in fetch_topic_pages(language, localized_topic, pages_per_topic):
                    page["topic"] = topic
                    pages[page["url"]] = page
            except Exception as exc:
                print(json.dumps({"language": language, "topic": topic, "warning": str(exc)[:240]}), flush=True)
        if not pages:
            continue
        target = root / language / "multilingual.jsonl"
        target.parent.mkdir(parents=True, exist_ok=True)
        records = []
        for page in pages.values():
            records.append({
                "messages": [
                    {"role": "system", "content": f"You are LuqMind. Answer fluently in {language}. Use correct grammar and explain clearly."},
                    {"role": "user", "content": f"Explain the topic {page['title']} in {language}."},
                    {"role": "assistant", "content": page["text"] + f"\nSource: {page['url']}"}
                ]
            })
            manifest.append({key: page[key] for key in ("language", "topic", "title", "url")})
        target.write_text("\n".join(json.dumps(record, ensure_ascii=False) for record in records) + "\n", encoding="utf-8")
        print(json.dumps({"language": language, "articles": len(pages), "bytes": target.stat().st_size}), flush=True)
    manifest_path = root / "sources.json"
    manifest_path.write_text(json.dumps({
        "source": "Wikipedia via the public MediaWiki Action API",
        "attribution": "Wikipedia text is generally available under CC BY-SA and GFDL; retain attribution and comply with the applicable page licenses.",
        "articles": manifest
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not manifest:
        raise SystemExit("Wikipedia returned no training articles; refusing to train on an empty corpus.")
    return manifest

def main():
    parser = argparse.ArgumentParser(description="Build a multilingual LuqMind training corpus from Wikipedia.")
    parser.add_argument("--output-dir", default="data/wikipedia")
    parser.add_argument("--languages", default=",".join(DEFAULT_LANGUAGES))
    parser.add_argument("--topics", default=",".join(DEFAULT_TOPICS))
    parser.add_argument("--pages-per-topic", type=int, default=1)
    args = parser.parse_args()
    languages = tuple(item.strip().lower() for item in args.languages.split(",") if item.strip())
    topics = tuple(item.strip() for item in args.topics.split(",") if item.strip())
    if not languages or not topics or not 1 <= args.pages_per_topic <= 5:
        raise SystemExit("Provide languages, topics and pages-per-topic between 1 and 5.")
    build_corpus(args.output_dir, languages, topics, args.pages_per_topic)

if __name__ == "__main__":
    main()

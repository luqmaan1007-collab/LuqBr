import re
import sys
import requests
from bs4 import BeautifulSoup
from ddgs import DDGS

def clean(text):
    return re.sub(r"\\s+", " ", text).strip()

def research(question):
    print("Searching the public web…")
    with DDGS() as ddgs:
        results = list(ddgs.text(question, max_results=5))
    if not results:
        print("No results found.")
        return
    terms = [t for t in re.findall(r"[a-z0-9]{4,}", question.lower())]
    collected = []
    for item in results:
        url = item.get("href", "")
        snippet = clean(item.get("body", ""))
        title = clean(item.get("title", ""))
        text = snippet
        try:
            response = requests.get(url, timeout=8, headers={"User-Agent": "LuqMindResearch/0.1"})
            response.raise_for_status()
            soup = BeautifulSoup(response.text, "html.parser")
            for tag in soup(["script", "style", "nav", "footer", "header"]):
                tag.decompose()
            paragraphs = [clean(p.get_text(" ", strip=True)) for p in soup.find_all(["p", "article"])]
            paragraphs = [p for p in paragraphs if len(p) > 100]
            if paragraphs:
                text = " ".join(paragraphs[:8])[:5000]
        except requests.RequestException:
            pass
        score = sum(text.lower().count(term) for term in terms)
        collected.append((score, title, url, text[:1800]))
    collected.sort(key=lambda x: x[0], reverse=True)
    print("\\nLuqMind research notes (extractive; not an LLM):\\n")
    for number, (_, title, url, text) in enumerate(collected[:4], 1):
        print(f"{number}. {title}\\n{text}\\nSource: {url}\\n")

if __name__ == "__main__":
    question = " ".join(sys.argv[1:]).strip()
    if not question:
        question = input("Ask LuqMind: ").strip()
    if question:
        research(question)
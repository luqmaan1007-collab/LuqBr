#!/usr/bin/env python3
"""Generate and run 68,000 safe, random WordNet-backed ENGCODE word commands.

Each selected English lemma is assigned one deterministic text operation.
The executor only transforms/prints text; it never evaluates Python or shell
code from a source file.
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sys
import tarfile
import urllib.request
from pathlib import Path
from typing import Iterable

COUNT = 68_000
SEED = 1007
WORDNET_URL = "https://wordnetcode.princeton.edu/3.0/WordNet-3.0.tar.gz"
WORDNET_FILES = ("data.noun", "data.verb", "data.adj", "data.adv")
README_START = "<!-- ENGCODE_GENERATED_WORDS_START -->"
README_END = "<!-- ENGCODE_GENERATED_WORDS_END -->"
ACTIONS = (
    "print", "uppercase", "lowercase", "titlecase",
    "reverse", "shout", "count_chars", "count_words",
)
RESERVED = {
    "say", "ask", "answer", "if", "otherwise", "finish", "repeat",
    "times", "function", "type", "field", "call", "use", "include", "api",
}


def wordnet_words() -> list[str]:
    """Download WordNet 3.0 and extract single-token English lemmas."""
    request = urllib.request.Request(
        WORDNET_URL, headers={"User-Agent": "ENGCODE-word-executor/1.0"}
    )
    with urllib.request.urlopen(request, timeout=90) as response:
        archive_bytes = response.read()

    found: set[str] = set()
    import io
    with tarfile.open(fileobj=io.BytesIO(archive_bytes), mode="r:gz") as archive:
        members = {Path(member.name).name: member for member in archive.getmembers()
                   if Path(member.name).name in WORDNET_FILES}
        for filename in WORDNET_FILES:
            member = members.get(filename)
            if member is None:
                raise RuntimeError(f"WordNet archive is missing {filename}")
            stream = archive.extractfile(member)
            if stream is None:
                raise RuntimeError(f"Cannot read WordNet file {filename}")
            for raw in stream:
                line = raw.decode("utf-8", errors="ignore")
                if not line or not line[0].isdigit():
                    continue
                fields = line.split()
                if len(fields) < 5:
                    continue
                try:
                    word_count = int(fields[3], 16)
                except ValueError:
                    continue
                for index in range(word_count):
                    lemma = fields[4 + index * 2].lower()
                    lemma = lemma.replace("_", "")
                    if (2 <= len(lemma) <= 24
                            and re.fullmatch(r"[a-z]+", lemma)
                            and lemma not in RESERVED):
                        found.add(lemma)
    return sorted(found)


def assign_words(words: Iterable[str], count: int, seed: int) -> dict[str, str]:
    candidates = sorted(set(words))
    if len(candidates) < count:
        raise RuntimeError(
            f"Need {count:,} unique English words; source supplied {len(candidates):,}"
        )
    rng = random.Random(seed)
    selected = rng.sample(candidates, count)
    return {word: rng.choice(ACTIONS) for word in selected}


def render_readme(mapping: dict[str, str]) -> str:
    lines = [
        README_START,
        "",
        f"**Generated command vocabulary: {len(mapping):,} words.**",
        "",
        "Each listed WordNet English word is an executable command in the "
        "Python word executor. The action column is exactly what that word "
        "does when it appears first on a command line. The assignment is "
        "random but repeatable for the configured seed.",
        "",
        "| Word | What it does |",
        "|---|---|",
    ]
    for word, action in sorted(mapping.items()):
        lines.append(f"| `{word}` | `{action}` |")
    lines.extend(["", README_END])
    return "\n".join(lines)


def update_readme(path: Path, mapping: dict[str, str]) -> None:
    text = path.read_text(encoding="utf-8")
    section = render_readme(mapping)
    if README_START in text and README_END in text:
        before = text.split(README_START, 1)[0].rstrip()
        after = text.split(README_END, 1)[1].lstrip()
        updated = before + "\n\n" + section + ("\n\n" + after if after else "\n")
    else:
        updated = text.rstrip() + "\n\n## Complete generated word-by-word command list\n\n" + section + "\n"
    path.write_text(updated, encoding="utf-8")


def generate(args: argparse.Namespace) -> None:
    words = wordnet_words()
    mapping = assign_words(words, args.count, args.seed)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "version": 1,
        "source": "Princeton WordNet 3.0",
        "source_url": "https://wordnet.princeton.edu/",
        "seed": args.seed,
        "count": len(mapping),
        "actions": ACTIONS,
        "words": mapping,
    }
    args.output.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n",
                           encoding="utf-8")
    update_readme(args.readme, mapping)
    print(f"Generated {len(mapping):,} executable English word commands.")
    print(f"Vocabulary: {args.output}")
    print(f"Word-by-word README: {args.readme}")


def load_mapping(path: Path) -> dict[str, str]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    mapping = payload.get("words")
    if not isinstance(mapping, dict) or len(mapping) != payload.get("count"):
        raise ValueError("Vocabulary file is invalid or its word count does not match")
    invalid = {word: action for word, action in mapping.items()
               if action not in ACTIONS or not re.fullmatch(r"[a-z]+", word)}
    if invalid:
        raise ValueError(f"Vocabulary contains invalid entries: {list(invalid)[:3]}")
    return mapping


def execute(action: str, text: str) -> str:
    if action == "print":
        return text
    if action == "uppercase":
        return text.upper()
    if action == "lowercase":
        return text.lower()
    if action == "titlecase":
        return text.title()
    if action == "reverse":
        return text[::-1]
    if action == "shout":
        return text.upper() + ("!" if text else "")
    if action == "count_chars":
        return str(len(text))
    if action == "count_words":
        return str(len(text.split()))
    raise ValueError(f"Unsupported action: {action}")


def run_file(source: Path, mapping: dict[str, str]) -> int:
    for line_number, raw in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
        stripped = raw.strip()
        if not stripped or stripped.startswith("#"):
            continue
        word, separator, argument = stripped.partition(" ")
        action = mapping.get(word.lower())
        if action is None:
            print(f"{source}:{line_number}: unknown word {word!r}", file=sys.stderr)
            return 2
        print(execute(action, argument if separator else ""))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", nargs="?", type=Path,
                        help="text file: one generated word followed by its text per line")
    parser.add_argument("--vocabulary", type=Path,
                        default=Path(__file__).resolve().parents[1] / "generated/word_actions.json")
    parser.add_argument("--generate", action="store_true",
                        help="download WordNet and generate the requested vocabulary")
    parser.add_argument("--count", type=int, default=COUNT)
    parser.add_argument("--seed", type=int, default=SEED)
    parser.add_argument("--readme", type=Path,
                        default=Path(__file__).resolve().parents[1] / "README.md")
    parser.add_argument("--output", type=Path,
                        default=Path(__file__).resolve().parents[1] / "generated/word_actions.json")
    parser.add_argument("--list-actions", action="store_true")
    args = parser.parse_args()

    if args.generate:
        if args.count < 1 or args.count > 200_000:
            parser.error("--count must be between 1 and 200000")
        generate(args)
        return 0
    if args.list_actions:
        print("\n".join(ACTIONS))
        return 0
    if args.source is None:
        parser.error("provide a source file or use --generate")
    mapping = load_mapping(args.vocabulary)
    return run_file(args.source, mapping)


if __name__ == "__main__":
    raise SystemExit(main())

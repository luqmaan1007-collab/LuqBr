package main

import (
	"strings"
	"testing"
)

func TestEnglishVocabularyNormalizesExecutableSynonyms(t *testing.T) {
	source := "display \"hello\"\nrequest \"name?\"\nloop 2 times\n  announce \"again\"\nend loop\nwhen the answer is yes\n  speak \"yes\"\nelse\n  echo \"no\"\nclose if\n"
	got := normalizeEnglishVocabulary(source)
	for _, want := range []string{
		"say \"hello\"", "ask \"name?\"", "repeat 2 times",
		"say \"again\"", "finish repeat", "if the answer is yes",
		"otherwise", "finish if",
	} {
		if !strings.Contains(got, want) { t.Fatalf("normalized source missing %q:\n%s", want, got) }
	}
	p := parser{lines: strings.Split(got, "\n")}
	ast, err := p.block("")
	if err != nil { t.Fatalf("synonym program should parse: %v\n%s", err, got) }
	if len(ast) != 4 { t.Fatalf("expected 4 top-level statements, got %d", len(ast)) }
}

func TestEnglishVocabularyDoesNotRewriteStringsOrComments(t *testing.T) {
	source := "# display should stay a comment\nsay \"display print loop\"\nunknown display\n"
	got := normalizeEnglishVocabulary(source)
	if !strings.Contains(got, "# display should stay a comment") ||
		!strings.Contains(got, "say \"display print loop\"") ||
		!strings.Contains(got, "unknown display") {
		t.Fatalf("normalizer rewrote protected text:\n%s", got)
	}
}

func TestEnglishVocabularyKeepsUnknownWordsForDiagnostics(t *testing.T) {
	got := normalizeEnglishVocabulary("flibbertigibbet \"x\"\n")
	if got != "flibbertigibbet \"x\"\n" { t.Fatalf("unknown word changed: %q", got) }
}

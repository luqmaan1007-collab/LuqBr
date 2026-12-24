package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestGeneratedWordCatalogueHas68000Entries(t *testing.T) {
	actions, err := generatedWordActionMap()
	if err != nil {
		t.Fatal(err)
	}
	if len(actions) != 68000 {
		t.Fatalf("got %d generated words, want 68000", len(actions))
	}
}

func TestGeneratedWordActions(t *testing.T) {
	cases := []struct {
		action, input, want string
	}{
		{"print", "Hello World", "Hello World"},
		{"uppercase", "Hello World", "HELLO WORLD"},
		{"lowercase", "Hello World", "hello world"},
		{"titlecase", "hello WORLD", "Hello World"},
		{"reverse", "hello", "olleh"},
		{"shout", "hello", "HELLO!"},
		{"count_chars", "hello", "5"},
		{"count_words", "one two three", "3"},
	}
	for _, tc := range cases {
		got, err := executeGeneratedWordAction(tc.action, tc.input)
		if err != nil {
			t.Fatalf("%s: %v", tc.action, err)
		}
		if got != tc.want {
			t.Errorf("%s(%q) = %q, want %q", tc.action, tc.input, got, tc.want)
		}
	}
}

func TestGeneratedWordCommandRunsThroughGoCompiler(t *testing.T) {
	actions, err := generatedWordActionMap()
	if err != nil {
		t.Fatal(err)
	}
	var word, action string
	for candidate, assigned := range actions {
		word, action = candidate, assigned
		break
	}
	input := "hello ENGCODE compiler"
	want, err := executeGeneratedWordAction(action, input)
	if err != nil {
		t.Fatal(err)
	}

	source := filepath.Join(t.TempDir(), "word.eng")
	if err := os.WriteFile(source, []byte(word+" "+input+"\n"), 0600); err != nil {
		t.Fatal(err)
	}
	module, err := parseSourceIR(source, TargetNative)
	if err != nil {
		t.Fatalf("compiler rejected generated word %q: %v", word, err)
	}
	statements, err := statementsFromIR(module)
	if err != nil {
		t.Fatal(err)
	}
	if len(statements) != 1 || statements[0].kind != "say" || statements[0].text != want {
		t.Fatalf("word command lowered incorrectly: got %#v, want output %q", statements, want)
	}
}

func TestUnknownWordIsNotSilentlyAcceptedAsCommand(t *testing.T) {
	expanded, err := expandGeneratedWordCommands("notarealengcodeword some text")
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(expanded, "say ") {
		t.Fatalf("unknown word unexpectedly became an executable command: %s", expanded)
	}
}

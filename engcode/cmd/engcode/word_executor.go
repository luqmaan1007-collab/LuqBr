package main

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"strconv"
	"strings"
	"sync"
	"unicode/utf8"
)

// word_actions.json is generated from the same 68,000-word mapping used by
// tools/engcode_words.py. Embedding it makes the compiler self-contained.
//
//go:embed word_actions.json
var generatedWordActionsJSON []byte

type generatedWordCatalog struct {
	Count int               `json:"count"`
	Words map[string]string `json:"words"`
}

var (
	wordCatalogOnce sync.Once
	wordCatalog     map[string]string
	wordCatalogErr  error
)

func generatedWordActionMap() (map[string]string, error) {
	wordCatalogOnce.Do(func() {
		var catalog generatedWordCatalog
		if err := json.Unmarshal(generatedWordActionsJSON, &catalog); err != nil {
			wordCatalogErr = fmt.Errorf("decode embedded ENGCODE word catalogue: %w", err)
			return
		}
		if catalog.Count != 68000 || len(catalog.Words) != 68000 {
			wordCatalogErr = fmt.Errorf("embedded ENGCODE word catalogue must contain exactly 68,000 words (metadata=%d entries=%d)", catalog.Count, len(catalog.Words))
			return
		}
		for word, action := range catalog.Words {
			if word == "" || strings.Trim(word, "abcdefghijklmnopqrstuvwxyz") != "" {
				wordCatalogErr = fmt.Errorf("invalid word in embedded ENGCODE catalogue: %q", word)
				return
			}
			switch action {
			case "print", "uppercase", "lowercase", "titlecase", "reverse", "shout", "count_chars", "count_words":
			default:
				wordCatalogErr = fmt.Errorf("invalid action %q for ENGCODE word %q", action, word)
				return
			}
		}
		wordCatalog = catalog.Words
	})
	return wordCatalog, wordCatalogErr
}

func executeGeneratedWordAction(action, input string) (string, error) {
	switch action {
	case "print":
		return input, nil
	case "uppercase":
		return strings.ToUpper(input), nil
	case "lowercase":
		return strings.ToLower(input), nil
	case "titlecase":
		fields := strings.Fields(input)
		for i, field := range fields {
			runes := []rune(strings.ToLower(field))
			if len(runes) > 0 {
				runes[0] = []rune(strings.ToUpper(string(runes[0])))[0]
			}
			fields[i] = string(runes)
		}
		return strings.Join(fields, " "), nil
	case "reverse":
		runes := []rune(input)
		for left, right := 0, len(runes)-1; left < right; left, right = left+1, right-1 {
			runes[left], runes[right] = runes[right], runes[left]
		}
		return string(runes), nil
	case "shout":
		result := strings.ToUpper(input)
		if input != "" {
			result += "!"
		}
		return result, nil
	case "count_chars":
		return strconv.Itoa(utf8.RuneCountInString(input)), nil
	case "count_words":
		return strconv.Itoa(len(strings.Fields(input))), nil
	default:
		return "", fmt.Errorf("unsupported generated ENGCODE word action %q", action)
	}
}

// expandGeneratedWordCommands lowers a generated word command to a normal
// say statement. This happens in the shared front end, so check, run, and
// native build all understand the same 68,000 commands.
func expandGeneratedWordCommands(source string) (string, error) {
	actions, err := generatedWordActionMap()
	if err != nil {
		return "", err
	}
	lines := strings.Split(source, "\n")
	for i, raw := range lines {
		trimmed := strings.TrimSpace(raw)
		if trimmed == "" || strings.HasPrefix(trimmed, "#") {
			continue
		}
		wordEnd := strings.IndexAny(trimmed, " \t")
		word, argument := trimmed, ""
		if wordEnd >= 0 {
			word, argument = trimmed[:wordEnd], strings.TrimSpace(trimmed[wordEnd:])
		}
		action, ok := actions[strings.ToLower(word)]
		if !ok {
			continue
		}
		result, err := executeGeneratedWordAction(action, argument)
		if err != nil {
			return "", fmt.Errorf("line %d: %w", i+1, err)
		}
		lines[i] = "say " + strconv.Quote(result)
	}
	return strings.Join(lines, "\n"), nil
}

package main

import (
	"strings"
	"unicode"
)

// ENGCODE's vocabulary maps English surface forms to a small, explicit set of
// executable grammar instructions. It deliberately normalizes only the first
// word of a statement, never words inside quoted text or comments.
var englishInstructionAliases = map[string]string{
	// Output
	"say":"say", "display":"say", "print":"say", "show":"say",
	"tell":"say", "write":"say", "announce":"say", "speak":"say",
	"output":"say", "echo":"say", "present":"say", "state":"say",
	// Input
	"ask":"ask", "request":"ask", "read":"ask", "prompt":"ask",
	"input":"ask", "question":"ask", "collect":"ask", "gather":"ask",
	// Repetition
	"repeat":"repeat", "loop":"repeat", "iterate":"repeat",
	"reiterate":"repeat", "cycle":"repeat",
	// Branch delimiters
	"otherwise":"otherwise", "else":"otherwise", "alternatively":"otherwise",
	"finish":"finish", "end":"finish", "close":"finish",
}

var englishEndAliases = map[string]string{
	"if":"if", "conditional":"if",
	"repeat":"repeat", "loop":"repeat", "iteration":"repeat",
	"function":"function", "procedure":"function",
}

// normalizeEnglishVocabulary converts supported English synonyms to canonical
// grammar words before parsing. It is intentionally conservative: unknown
// words are preserved so the parser can report a useful error.
func normalizeEnglishVocabulary(source string) string {
	lines := strings.Split(source, "\n")
	for i, line := range lines {
		trimmed := strings.TrimSpace(line)
		if trimmed == "" || strings.HasPrefix(trimmed, "#") { continue }
		indent := line[:len(line)-len(strings.TrimLeftFunc(line, unicode.IsSpace))]
		lower := strings.ToLower(trimmed)

		if lower == "if the answer is yes" || lower == "when the answer is yes" ||
			lower == "if answer is yes" || lower == "when answer is yes" {
			lines[i] = indent + "if the answer is yes"
			continue
		}
		if strings.HasPrefix(lower, "finish ") || strings.HasPrefix(lower, "end ") || strings.HasPrefix(lower, "close ") {
			fields := strings.Fields(trimmed)
			if len(fields) == 2 {
				endKind := englishEndAliases[strings.ToLower(fields[1])]
				if endKind != "" { lines[i] = indent + "finish " + endKind; continue }
			}
		}
		if lower == "else" || lower == "alternatively" {
			lines[i] = indent + "otherwise"
			continue
		}
		fields := strings.Fields(trimmed)
		if len(fields) == 0 { continue }
		canonical, ok := englishInstructionAliases[strings.ToLower(fields[0])]
		if !ok { continue }
		if canonical == "otherwise" || canonical == "finish" { continue }
		rest := strings.TrimSpace(trimmed[len(fields[0]):])
		lines[i] = indent + canonical
		if rest != "" { lines[i] += " " + rest }
	}
	return strings.Join(lines, "\n")
}

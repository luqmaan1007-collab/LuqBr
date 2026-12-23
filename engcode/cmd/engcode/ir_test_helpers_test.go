package main

import (
	"os"
	"strings"
)

func splitLines(s string) []string { return strings.Split(s,"\n") }
func writeTestFile(path,content string) error { return os.WriteFile(path,[]byte(content),0600) }

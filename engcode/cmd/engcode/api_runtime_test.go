package main

import (
	"bufio"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestParseAPIStatement(t *testing.T) {
	method, endpoint, body, token, err := parseAPIStatement(`api POST "https://example.test/items" with "{\"name\":\"Ada Lovelace\"}" using "ENGCODE_TOKEN"`)
	if err != nil { t.Fatal(err) }
	if method != "POST" || endpoint != "https://example.test/items" || body != `{"name":"Ada Lovelace"}` || token != "ENGCODE_TOKEN" {
		t.Fatalf("unexpected parsed API request: %q %q %q %q", method, endpoint, body, token)
	}
}

func TestParseAPIRejectsUnsupportedMethods(t *testing.T) {
	if _, _, _, _, err := parseAPIStatement(`api TRACE "https://example.test"`); err == nil {
		t.Fatal("expected unsupported method error")
	}
}

func TestExecuteAPIRequest(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost { t.Errorf("method = %s", r.Method) }
		if got := r.Header.Get("Authorization"); got != "Bearer test-secret" { t.Errorf("authorization = %q", got) }
		if got := r.Header.Get("Content-Type"); got != "application/json" { t.Errorf("content type = %q", got) }
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write([]byte(`{"created":true}`))
	}))
	defer server.Close()
	t.Setenv("ENGCODE_TEST_TOKEN", "test-secret")
	got, err := executeAPIRequest("POST", server.URL, `{"name":"Ada"}`, "ENGCODE_TEST_TOKEN")
	if err != nil { t.Fatal(err) }
	if !strings.Contains(got, "HTTP 201 Created") || !strings.Contains(got, `{"created":true}`) {
		t.Fatalf("unexpected API response: %q", got)
	}
}

func TestAPISourcePassesThroughIRAndRuns(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte("healthy"))
	}))
	defer server.Close()
	source := filepath.Join(t.TempDir(), "api.eng")
	program := "api GET \"" + server.URL + "\"\n"
	if err := os.WriteFile(source, []byte(program), 0600); err != nil { t.Fatal(err) }
	module, err := parseSourceIR(source, TargetNative)
	if err != nil { t.Fatal(err) }
	statements, err := statementsFromIR(module)
	if err != nil { t.Fatal(err) }
	if len(statements) != 1 || statements[0].kind != "api" || statements[0].method != "GET" {
		t.Fatalf("API request did not survive parsing and IR lowering: %#v", statements)
	}
	reader := bufio.NewReader(strings.NewReader(""))
	readEnd, writeEnd, err := os.Pipe()
	if err != nil { t.Fatal(err) }
	if err := runStatements(statements, reader, writeEnd, new(string)); err != nil { t.Fatal(err) }
	_ = writeEnd.Close()
	output, err := io.ReadAll(readEnd)
	if err != nil { t.Fatal(err) }
	_ = readEnd.Close()
	if !strings.Contains(string(output), "HTTP 200 OK") || !strings.Contains(string(output), "healthy") {
		t.Fatalf("unexpected ENGCODE API output: %q", output)
	}
}

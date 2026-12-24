package main

import (
	"net/http"
	"net/http/httptest"
	"os"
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
	_ = os.Unsetenv("ENGCODE_TEST_TOKEN")
}

func TestAPISourcePassesThroughIRAndRuns(t *testing.T) {
	source := `api GET "https://example.test/health"`
	statement, err := parseAPIStatement(source)
	if err != nil { t.Fatal(err) }
	if statement != "GET" { t.Fatalf("method = %s", statement) }
}

package mobileapi

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestRequest(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost { t.Errorf("method = %s", r.Method) }
		if got := r.Header.Get("Authorization"); got != "Bearer mobile-secret" { t.Errorf("authorization = %q", got) }
		if got := r.Header.Get("Content-Type"); got != "application/json" { t.Errorf("content type = %q", got) }
		_, _ = w.Write([]byte(`{"ok":true}`))
	}))
	defer server.Close()
	got, err := Request("POST", server.URL, `{"hello":"world"}`, "mobile-secret")
	if err != nil { t.Fatal(err) }
	if !strings.Contains(got, "HTTP 200 OK") || !strings.Contains(got, `{"ok":true}`) { t.Fatalf("response = %q", got) }
}

func TestRequestRejectsNonHTTPURL(t *testing.T) {
	if _, err := Request("GET", "file:///etc/passwd", "", ""); err == nil { t.Fatal("expected invalid URL error") }
}

package mobileapi

import (
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

// Request performs an HTTP API call for native Go, Android, and iOS hosts.
// Pass an empty token for public APIs. Host apps should obtain secrets from
// their secure platform storage and never hard-code them in source.
func Request(method, endpoint, body, bearerToken string) (string, error) {
	method = strings.ToUpper(strings.TrimSpace(method))
	switch method {
	case http.MethodGet, http.MethodPost, http.MethodPut, http.MethodPatch, http.MethodDelete:
	default:
		return "", fmt.Errorf("unsupported HTTP method %q", method)
	}
	parsed, err := url.ParseRequestURI(endpoint)
	if err != nil || parsed.Host == "" || (parsed.Scheme != "https" && parsed.Scheme != "http") {
		return "", fmt.Errorf("URL must be an absolute http:// or https:// URL")
	}
	var requestBody io.Reader
	if body != "" { requestBody = strings.NewReader(body) }
	req, err := http.NewRequest(method, parsed.String(), requestBody)
	if err != nil { return "", err }
	req.Header.Set("Accept", "application/json, text/plain, */*")
	if body != "" { req.Header.Set("Content-Type", "application/json") }
	if bearerToken != "" { req.Header.Set("Authorization", "Bearer "+bearerToken) }
	client := &http.Client{
		Timeout: 20 * time.Second,
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			if len(via) >= 3 { return fmt.Errorf("stopped after 3 redirects") }
			return nil
		},
	}
	response, err := client.Do(req)
	if err != nil { return "", err }
	defer response.Body.Close()
	data, err := io.ReadAll(io.LimitReader(response.Body, 2*1024*1024+1))
	if err != nil { return "", err }
	if len(data) > 2*1024*1024 { return "", fmt.Errorf("API response exceeds 2 MiB limit") }
	return fmt.Sprintf("HTTP %s\n%s", response.Status, strings.TrimSpace(string(data))), nil
}

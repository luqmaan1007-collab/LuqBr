package main

import (
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"strconv"
	"strings"
	"time"
)

// parseAPIStatement accepts:
//   api GET "https://example.com/data"
//   api POST "https://example.com/items" with "{\"name\":\"Ada\"}" using "MY_API_TOKEN"
func parseAPIStatement(source string) (method, endpoint, body, tokenEnv string, err error) {
	rest := strings.TrimSpace(source)
	if len(rest) < 4 || !strings.EqualFold(rest[:4], "api ") {
		err = fmt.Errorf("expected api METHOD \"URL\"")
		return
	}
	rest = strings.TrimSpace(rest[4:])
	fields := strings.Fields(rest)
	if len(fields) == 0 {
		err = fmt.Errorf("expected API method GET, POST, PUT, PATCH, or DELETE")
		return
	}
	method = strings.ToUpper(fields[0])
	switch method {
	case "GET", "POST", "PUT", "PATCH", "DELETE":
	default:
		err = fmt.Errorf("unsupported API method %q", method)
		return
	}
	rest = strings.TrimSpace(rest[len(fields[0]):])
	endpoint, rest, err = takeQuotedArgument(rest)
	if err != nil { return }
	for strings.TrimSpace(rest) != "" {
		rest = strings.TrimSpace(rest)
		switch {
		case strings.HasPrefix(strings.ToLower(rest), "with "):
			if body != "" { err = fmt.Errorf("API body was specified more than once"); return }
			body, rest, err = takeQuotedArgument(strings.TrimSpace(rest[5:]))
			if err != nil { return }
		case strings.HasPrefix(strings.ToLower(rest), "using "):
			if tokenEnv != "" { err = fmt.Errorf("API token environment variable was specified more than once"); return }
			tokenEnv, rest, err = takeQuotedArgument(strings.TrimSpace(rest[6:]))
			if err != nil { return }
			if tokenEnv == "" || strings.ContainsAny(tokenEnv, " \t\r\n=") {
				err = fmt.Errorf("using expects an environment variable name")
				return
			}
		default:
			err = fmt.Errorf("unexpected API option %q", rest)
			return
		}
	}
	if endpoint == "" { err = fmt.Errorf("API URL cannot be empty"); return }
	if method == "GET" && body != "" { err = fmt.Errorf("GET requests cannot have a body"); return }
	return
}

func takeQuotedArgument(input string) (value, rest string, err error) {
	input = strings.TrimSpace(input)
	if input == "" || input[0] != '"' {
		err = fmt.Errorf("expected a quoted string")
		return
	}
	escaped := false
	for i := 1; i < len(input); i++ {
		switch {
		case escaped: escaped = false
		case input[i] == '\\': escaped = true
		case input[i] == '"':
			value, err = strconv.Unquote(input[:i+1])
			if err != nil { return "", "", fmt.Errorf("invalid quoted string: %w", err) }
			rest = strings.TrimSpace(input[i+1:])
			return
		}
	}
	err = fmt.Errorf("unterminated quoted string")
	return
}

// executeAPIRequest performs a bounded HTTP request. Secrets are read at runtime
// from the named environment variable and are never embedded in source or logs.
func executeAPIRequest(method, endpoint, body, tokenEnv string) (string, error) {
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
	if tokenEnv != "" {
		token := os.Getenv(tokenEnv)
		if token == "" { return "", fmt.Errorf("environment variable %s is not set", tokenEnv) }
		req.Header.Set("Authorization", "Bearer "+token)
	}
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

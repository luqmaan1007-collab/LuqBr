# ENGCODE HTTP API calls

ENGCODE can call REST/HTTP APIs directly from a running `.eng` program. This is a compiler/runtime feature, not a package-catalog entry.

## GET

```eng
api GET "https://api.example.com/status"
```

## POST JSON

```eng
api POST "https://api.example.com/users" with "{\"name\":\"Ada\"}"
```

The runtime prints the HTTP status and response body. Supported methods are `GET`, `POST`, `PUT`, `PATCH`, and `DELETE`.

## Bearer-token authentication

Keep credentials outside source code. Set an environment variable before running ENGCODE:

```sh
export EXAMPLE_API_TOKEN="your-token"
engcode run main.eng
```

Then reference only its name in the source:

```eng
api GET "https://api.example.com/private" using "EXAMPLE_API_TOKEN"
api POST "https://api.example.com/users" with "{\"name\":\"Ada\"}" using "EXAMPLE_API_TOKEN"
```

The token is sent as an HTTP Bearer authorization header. ENGCODE does not print the token. Requests use a 20-second timeout, at most three redirects, and a 2 MiB response limit. Only absolute HTTP and HTTPS URLs are accepted.

**Current target note:** API calls are supported by `engcode run` (the Go interpreter/runtime). The native C `engcode build` backend currently rejects API-call instructions instead of silently generating a non-working executable.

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

## Platform support

- **Go runtime:** `engcode run` executes API statements with Go's `net/http`.
- **Native C:** `engcode build` emits libcurl calls. Install libcurl development headers and library (`libcurl4-openssl-dev` on Debian/Ubuntu). Override link flags with `CURL_CFLAGS` and `CURL_LIBS` when using a non-system libcurl.
- **Web:** `engcode web build` emits browser `fetch()` calls. The browser may block cross-origin requests (CORS). When `using` is present, the browser prompts for the token at runtime; browser-side secrets are visible to the user and must not be treated as server-side secrets.
- **Android:** the Go runtime cross-build is produced for Android arm64, and the shared API bridge is packaged as `engcode-api.aar` for Android host apps.
- **iOS:** the `ENGCODEAPI.xcframework` is built from the shared Go API package on macOS CI. An iOS host app can call its `Request` method and store tokens in iOS Keychain. These are native API bridge SDKs, not yet complete native Android/iOS compiler apps or full `.eng` compiler ports.

The shared mobile API bridge enforces HTTP/HTTPS URLs, a 20-second timeout, at most three redirects, and a 2 MiB response limit. The C backend uses libcurl and the same method/body/Bearer-token syntax.

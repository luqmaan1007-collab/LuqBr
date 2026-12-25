# LuqMind API client examples

Set `BASE_URL` to the LuqMind machine's reachable address and `API_KEY` to its gateway key. Keep keys in secure platform storage; never hardcode production secrets in distributed apps.

## Web (JavaScript)

```javascript
const response = await fetch(`${BASE_URL}/v1/chat/completions`, {
  method: "POST",
  headers: {
    "Authorization": `Bearer ${API_KEY}`,
    "Content-Type": "application/json"
  },
  body: JSON.stringify({
    model: "luqmind-v1",
    messages: [{ role: "user", content: "Hello LuqMind" }],
    stream: false
  })
});
if (!response.ok) throw new Error(await response.text());
const result = await response.json();
console.log(result.choices[0].message.content);
```

## Android (Kotlin)

```kotlin
val body = """{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}],"stream":false}"""
val request = Request.Builder()
    .url("$baseUrl/v1/chat/completions")
    .header("Authorization", "Bearer $apiKey")
    .post(body.toRequestBody("application/json".toMediaType()))
    .build()
val response = OkHttpClient().newCall(request).execute()
val result = response.body?.string()
```

## iOS and macOS (Swift)

```swift
var request = URLRequest(url: URL(string: "(baseURL)/v1/chat/completions")!)
request.httpMethod = "POST"
request.setValue("Bearer (apiKey)", forHTTPHeaderField: "Authorization")
request.setValue("application/json", forHTTPHeaderField: "Content-Type")
request.httpBody = try JSONSerialization.data(withJSONObject: [
    "model": "luqmind-v1",
    "messages": [["role": "user", "content": "Hello"]],
    "stream": false
])
let (data, _) = try await URLSession.shared.data(for: request)
let result = try JSONSerialization.jsonObject(with: data)
```

## Windows (C#)

```csharp
using var client = new HttpClient();
client.DefaultRequestHeaders.Authorization =
    new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", apiKey);
var payload = new {
    model = "luqmind-v1",
    messages = new[] { new { role = "user", content = "Hello" } },
    stream = false
};
var response = await client.PostAsJsonAsync(
    $"{baseUrl}/v1/chat/completions", payload);
response.EnsureSuccessStatusCode();
var json = await response.Content.ReadFromJsonAsync<JsonElement>();
```

## Linux (curl)

```bash
curl "$BASE_URL/v1/chat/completions" \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"luqmind-v1","messages":[{"role":"user","content":"Hello"}],"stream":false}'
```

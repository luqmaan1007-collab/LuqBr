# LuqMind Developer Console

The static developer console is published with GitHub Pages. It supports gateway connection, API-key creation and revocation, a streaming chat playground, and cross-platform request examples.

## Launch the temporary GitHub Actions gateway

Before running the workflow, create a repository Actions secret named `LUQMIND_ADMIN_KEY` with a random value of at least 32 characters.

Open Actions → **LuqMind Train and Six-Hour Gateway** → **Run workflow**. The workflow trains the local byte-level transformer from `LuqMind/data/*.txt`, stores the checkpoint as a short-retention artifact, starts the API with those weights, and creates a temporary HTTPS URL. The URL appears in the serving job's summary.

The serving job runs on a temporary GitHub-hosted CPU runner for nearly six hours. The service, generated API keys, and tunnel URL stop being available when that job ends. It is not permanent hosting.

## Connect the console

1. Open the published Pages dashboard.
2. Copy the HTTPS gateway URL from the workflow run summary.
3. Enter the URL and the repository's `LUQMIND_ADMIN_KEY` in the gateway connection panel.
4. Create an app key in the key manager.
5. Enter that app key in the streaming chatbot.

The admin key controls key creation, listing, and revocation. Keep it private. The server stores only SHA-256 hashes of issued app keys. A newly created key is returned once and cannot be recovered later.

## API endpoints

- `GET /health`
- `GET /v1/models`
- `POST /v1/chat/completions`
- `GET /v1/keys` — admin only
- `POST /v1/keys` — admin only
- `DELETE /v1/keys/{id}` — admin only

Set `"stream": true` for Server-Sent Events. Stream chunks contain `choices[0].delta.content` and finish with `data: [DONE]`.

## Security

The temporary tunnel URL is publicly reachable. API routes require bearer keys. Never put the admin key in an app, frontend bundle, source control, or public log. Use generated app keys for client access and a trusted backend for public production applications. The Actions runner is temporary and is not a production hosting service.

## Model status

The current gateway loads LuqMind's own locally trained byte-level causal transformer. It does not forward prompts to an external AI model provider or download a pretrained model. The current model is a small prototype; the 7-trillion-parameter and 500-billion-token goals are not achieved. The API reports the actual parameter count and recorded training metadata from the checkpoint.

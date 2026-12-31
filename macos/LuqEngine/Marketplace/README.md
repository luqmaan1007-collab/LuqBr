# Lino Marketplace API

This is a deployable first-party catalogue service for global plugin and 3D-asset discovery. It stores ZIP packages, validates package manifests and paths, authenticates publishers, holds submissions for moderation, and serves only approved packages in public search.

## Deploy

Build and run the container with a persistent volume mounted at `/data`:

```sh
docker build -t lino-marketplace .
docker run --name lino-marketplace -p 8787:8787 \
  -e PORT=8787 \
  -e LINO_MARKETPLACE_DATA=/data \
  -e LINO_PUBLISHER_TOKENS='publisher-token-1=publisher-id' \
  -e LINO_MODERATOR_TOKEN='replace-with-a-long-random-secret' \
  -v lino-marketplace-data:/data \
  lino-marketplace
```

Use HTTPS behind a reverse proxy. Keep publisher and moderator secrets outside source control. Configure a distinct token for every publisher. The service does not ship with default credentials.

## API

- `GET /health`
- `GET /v1/search?q=vehicle&kind=asset` — public search, published packages only.
- `GET /v1/packages/{package-id}` — download the latest published package for that ID.
- `POST /v1/publish?kind=plugin` or `kind=asset` — raw ZIP body, publisher bearer token; accepted packages enter moderation queue.
- `GET /v1/moderation/queue` — moderator bearer token.
- `POST /v1/moderation/{package-id}/approve` or `reject` — moderator bearer token.

Uploads are capped at 100 MB by default. ZIP entries are checked for absolute paths, traversal and unsafe separators. Plugin ZIPs require a root `lino-plugin.json` and JavaScript entry file. Asset ZIPs require a root `lino-asset.json` and a packaged glTF/GLB model. All packages require an author, description, reverse-domain package ID and semantic version.

## Security and operations

- Only packages with status `published` appear in public search and download endpoints.
- Uploads are stored as pending review; publishing requires an explicit moderator action.
- SHA-256 digests are recorded for integrity verification.
- Use isolated storage, backups, rate limiting, malware scanning and audit logging at the deployment edge before accepting untrusted public uploads.
- Publisher accounts are provisioned by the service operator through environment tokens in this initial service; there is no self-service account registration.
- This service is source code only until deployed to a public HTTPS host and configured in Lino. It is not automatically online from a Git commit.

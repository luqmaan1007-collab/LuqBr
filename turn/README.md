# LuqBr TURN relay

This folder deploys a Coturn TURN relay on a Linux VPS. GitHub Actions deploys the
container; the VPS provides the always-on network service. GitHub-hosted Actions
runners are temporary and are not the TURN server.

## VPS requirements

- A Linux VPS with a public IPv4 address.
- Docker Engine and the Docker Compose plugin installed.
- Firewall/security-group access for:
  - UDP 3478 (TURN)
  - TCP 3478 (TURN over TCP)
  - UDP 49160-49200 (media relay range)

The current configuration does not enable TLS/DTLS. Do not advertise a
`turns:` URL unless TLS certificates and Coturn TLS settings are configured.

## GitHub Actions secrets

In the LuqBr repository, open Settings -> Secrets and variables -> Actions and
create these repository secrets:

- `TURN_HOST`: VPS public IP or SSH hostname.
- `TURN_USER`: SSH username.
- `TURN_SSH_KEY`: private SSH key authorized on the VPS.
- `TURN_PUBLIC_IP`: VPS public IPv4 address.
- `TURN_REALM`: DNS name or realm label for this TURN server.
- `TURN_SHARED_SECRET`: long random secret used by Coturn REST authentication.
- Optional `TURN_SSH_PORT`: SSH port; defaults to 22.

On the VPS, the SSH user must be able to run Docker (or the workflow's docker
commands must be adapted for sudo). Docker and the Compose plugin must already
be installed.

## Deploy

Push a change under `turn/` or `.github/workflows/deploy-turn.yml`, or run
**LuqBr TURN Relay Deploy** manually from the Actions tab. The workflow copies
the Compose file and writes the secret environment file on the VPS over SSH,
then runs `docker compose pull` and `docker compose up -d`.

## Client integration

The application must obtain short-lived TURN credentials from a trusted
backend using Coturn's REST authentication scheme. Never put
`TURN_SHARED_SECRET` in browser/mobile client code or commit it to Git.

The client ICE server entry will have this general shape (the values must be
issued by your backend):

```js
{
  urls: [
    "turn:YOUR_VPS_PUBLIC_IP:3478?transport=udp",
    "turn:YOUR_VPS_PUBLIC_IP:3478?transport=tcp"
  ],
  username: "BACKEND_ISSUED_EXPIRY_USERNAME",
  credential: "BACKEND_ISSUED_PASSWORD"
}
```

TURN relays media when a direct peer-to-peer path cannot be established. It
does not provide matchmaking or signaling: the app still needs a signaling
channel to exchange WebRTC offers, answers, and ICE candidates. This repository
currently contains runner setup files but no chess application source, so bot
colour selection and random colour assignment for human matches cannot be
implemented here until the actual app source is added.

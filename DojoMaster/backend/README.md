# DojoMaster backend

Node.js 20+, Express, PostgreSQL, JWT access/refresh tokens, chess.js move validation and WebSocket match updates.

## Environment

Set these server environment variables:

- `PORT` (defaults to 8788)
- `DATABASE_URL` (PostgreSQL connection string)
- `PGSSL` (`false` only for a trusted local database; otherwise TLS is enabled)
- `JWT_ACCESS_SECRET` (unique random secret, at least 32 characters)
- `JWT_REFRESH_SECRET` (different unique random secret, at least 32 characters)
- `CORS_ORIGIN` (comma-separated allowed web origins; keep empty for native iOS clients unless a web client is deployed)

The server applies `schema.sql` at startup. The database user must be allowed to create the extension and tables.

## Run locally

```sh
npm install
cp .env.example .env
npm start
```

## iOS build configuration

Add a GitHub Actions repository secret named `DOJOMASTER_API_URL` containing the public HTTPS origin of the deployed backend, for example `https://your-service.example`. The iOS workflow injects it into the app's Info.plist. Do not commit credentials or JWT secrets.

## Multiplayer

- `POST /chess/queue` joins or pairs a player with the closest-rated eligible player worldwide. It starts at ±100 ELO and expands by 50 points every 10 seconds, up to ±300. Both players' wait times are considered; no country or region partition is applied. The closest rating difference is selected first, then the longest-waiting candidate. Queue pairing is serialized in PostgreSQL so two requests cannot claim the same opponent.
- `DELETE /chess/queue` leaves the queue.
- `GET /chess/matches/:id` retrieves a match for either participant.
- `POST /chess/matches/:id/move` validates a legal move using chess.js, checks whose turn it is, stores the new FEN and broadcasts a WebSocket update.
- Connect to `wss://your-service.example/realtime?token=<access-token>` for match update events.
- `GET /chess/rating` and `GET /chess/leaderboard` expose server-calculated ratings.
- `POST /friends/request`, `GET /friends/requests`, `POST /friends/requests/:id/accept`, `GET /friends` and `GET /friends/streaks` implement friend relationships and activity streaks.

The matchmaking queue and rating database are global to this deployed service. A single running service is enough for the current queue implementation; PostgreSQL transactions serialize queue pairing. For high traffic, move pairing into a dedicated worker and add queue partitioning.

CrazyGames does not host game servers. The app's native iOS chess multiplayer therefore uses this backend. A separate HTML5 distribution can integrate CrazyGames' SDK when submitted to that platform.

## Render deployment

The repository-root render.yaml is a Blueprint for a Node web service and a persistent PostgreSQL database. In Render, choose New → Blueprint, connect this repository, and select branch feat/dojomaster-ios. Render provisions the API and database, generates independent JWT secrets, and wires the database connection into the service. The database uses the Basic 256 MB plan and is a paid resource; review the current Render price before confirming.

After the service is live:
1. Open the web service and copy its public HTTPS URL.
2. In GitHub, open Settings → Secrets and variables → Actions and create/update DOJOMASTER_API_URL with that URL (no trailing slash).
3. Re-run the iOS workflow so the app is built with the backend URL.
4. Check https://YOUR-SERVICE.onrender.com/health; it should return {"status":"ok"}.

The database schema is applied automatically at API startup. Keep both generated JWT secrets private.

## Social graph and chess challenges

- GET /users/search?q=<name-or-email> searches accounts without exposing email addresses in search results.
- POST /users/:id/follow and DELETE /users/:id/follow follow/unfollow accounts.
- GET /social/followers and GET /social/following list the current user's social graph.
- POST /chess/invitations with a friendId UUID sends a chess challenge to an accepted friend.
- GET /chess/invitations lists incoming pending invitations.
- POST /chess/invitations/:id/accept creates a rated chess match; POST /chess/invitations/:id/decline declines it.

Following is independent from friendship. Chess challenges are restricted to accepted friends.
# LuqFootball backend plan

The first playable milestone is offline/local gameplay. Online play is intentionally not represented as working until a dedicated server and backend are deployed and tested.

## Proposed self-hosted development stack

- Nakama for accounts, friends, parties, matchmaking tickets, leaderboards and storage.
- PostgreSQL for Nakama persistence.
- Unreal dedicated server builds for authoritative match simulation.
- A server-only result submission path. Clients must never award coins, set ELO, or decide match outcomes.

A local development stack can be started with the official Nakama Docker Compose example after reviewing the upstream version and security configuration. Do not expose a development database or console publicly. Pin production images, configure TLS and backups, and add rate limits before any public test.

## Required server modules before online launch

1. Authentication and profile creation.
2. Friend requests and presence.
3. Private room invitations and short-lived invite codes.
4. Matchmaking tickets partitioned by region and rating.
5. Dedicated-server allocation and reconnect tokens.
6. Server-verified match results, ELO updates and rewards.
7. Inventory and squad persistence with transactional validation.
8. Chat moderation, reporting, blocking and retention controls.

No external paid API is required by the offline foundation. Public online deployment still requires hosting capacity; a free development tier is not a guarantee of free production hosting.

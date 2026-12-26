# LuqMind account and conversation storage

LuqMind stores password hashes and opaque session-token hashes in SQLite. Chat history is stored separately and scoped to the authenticated account. The gateway reads these paths:

- `LUQMIND_AUTH_PATH` — account records and sessions
- `LUQMIND_KEYS_PATH` — account API keys
- `LUQMIND_CONVERSATIONS_PATH` — saved conversations and cross-chat recall
- `LUQMIND_KNOWLEDGE_PATH` — retrieved Wikipedia pages

The GitHub Actions gateway restores and saves these SQLite files through the Actions cache as a continuity bridge. This is best-effort persistence, not a production database: cache entries can expire or be unavailable, and a cancelled runner may not finish saving its latest writes.

**Important:** GitHub-hosted Actions runners have temporary disks. A truly durable account system requires running the gateway on a host with a persistent volume, or configuring a managed database and adapting the storage layer to it. Point the four environment variables above at durable storage. Do not store account databases in the public static site or commit them to the repository.

If accounts were created before the continuity cache existed and their original runner database has already disappeared, those account records cannot be reconstructed from password hashes or browser tokens. The user must register again after durable storage is configured.

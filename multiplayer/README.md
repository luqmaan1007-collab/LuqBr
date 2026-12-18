# LuqBr hosted multiplayer (Supabase)

This replaces the need for a self-hosted TURN/VPS for **turn-based multiplayer game state**. Supabase hosts Postgres and Realtime; clients connect over HTTPS/WebSocket. It is not a TURN relay and does not stream desktop video.

## Setup

1. Create a Supabase project at https://supabase.com/dashboard.
2. In Authentication → Providers, enable **Anonymous Sign-Ins** (or implement a real sign-in flow).
3. Open SQL Editor and run `schema.sql`.
4. Copy the project URL and publishable/anon key from Project Settings → API.
5. Put these values in the chess app's runtime configuration:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`
6. Never put a Supabase service-role key in browser/mobile code.

## RPC contract

- `create_game_room({ p_game_type: 'chess' })` creates a room and randomly assigns the creator white or black.
- `join_game_room({ p_code })` joins a waiting room and assigns the opposite color.
- `submit_game_move({ p_room_id, p_expected_version, p_move, p_next_state })` serializes writes, checks room membership, turn ownership and version, and rejects stale/duplicate submissions.

Subscribe to Supabase Realtime Postgres Changes for `game_rooms` filtered by room `id`, and/or Broadcast on a private channel named `game:<room_id>` for transient events. Fetch the canonical room state after joining and after reconnecting.

## Important implementation note

The repository currently has a remote-browser controller in `runtime/mobile.html`, not a chessboard/game screen. These database APIs are ready for a chess client, but they are **not wired into a chess UI yet**. Connect the chess UI's create/join/move handlers to these RPCs and subscribe to room updates.

For production anti-cheat, validate chess legality on a trusted server/Edge Function (for example with chess.js) before accepting a move. The SQL RPC serializes moves and checks whose turn it is, but it does not itself prove that a move is legal. The client must not be trusted as the final chess rules authority.

## Hosting and costs

No VPS, public IP, SSH username, SSH key, or TURN deployment is required for turn-based chess. Supabase project usage is subject to its current plan limits. Players still need internet access to reach the hosted service.

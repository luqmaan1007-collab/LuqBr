# Trystero multiplayer, local 11v11 and PS5 visual target

## Requested player experience

LuqFootball is intended to support three separate match paths:

1. Offline career: one local player against AI, with local SaveGame persistence.
2. Online peer-to-peer: one player hosts a room and another joins using a room code. Gameplay traffic should travel directly between peers after connection establishment; there should be no LuqFootball-owned dedicated match server.
3. PS5 couch multiplayer: two DualSense controllers join locally. Controller 1 controls one club and controller 2 controls the opposing club. Each side fields eleven footballers. The human controls one selected footballer at a time and switches active footballer; AI controls the other ten teammates. This is a full 11-v-11 match with two human team captains, not only two footballers on the pitch.

## Trystero is not a native Unreal networking plugin

Trystero is a JavaScript WebRTC room and signaling library. Its default strategy uses public Nostr relays to discover peers and exchange encrypted WebRTC connection handshakes. Once connected, data travels peer-to-peer. This avoids operating a custom matchmaking or dedicated game server, but it is not literally infrastructure-free: public signaling relays are used, and some networks require TURN relaying when direct NAT traversal fails.

The current LuqFootball game is a native Unreal Engine C++ project. Trystero cannot be added to Build.cs as if it were an Unreal C++ module. A real integration requires a supported JavaScript/WebRTC runtime or a native WebRTC transport plugin, a bridge between that transport and Unreal's replication layer, platform-specific packaging, and security/host-migration handling. A browser/WebView lobby alone would not replicate Unreal gameplay actors.

### Intended Trystero room flow

- Host creates a private room and shares a short room code and optional password.
- Guest joins the room; both peers verify the room/session identity.
- Trystero performs peer discovery/signaling over its configured relay strategy.
- After WebRTC data-channel establishment, peers exchange compact input/state packets directly.
- The host is the session authority for match start, clock, score and player input validation.
- If direct connectivity fails, show a clear connection error or use a separately configured TURN option. Do not silently claim P2P when traffic is being relayed.
- Disconnects, late joins, duplicate inputs, packet loss, replay protection, room passwords, version mismatch and host departure need explicit handling.

Trystero's public relay strategy is documented at https://trystero.dev/docs/signaling-strategies/ and its WebRTC connection model at https://trystero.dev/guides/webrtc-without-signaling-server/.

### Platform boundary

Trystero's documented API is JavaScript/WebRTC. It is not a ready-made native Unreal or PS5 SDK. Android/iOS integration needs a tested WebRTC runtime bridge and platform packaging. PS5 online play needs a separate platform-approved networking implementation; the Trystero JavaScript package must not be represented as PS5-ready. The PS5 local two-controller mode does not need online networking.

## PS5 local 1v1 full-team mode

Required game-flow work:

- Enable two local Unreal players and bind each DualSense to a separate LocalPlayer.
- Assign LocalPlayer 0 to home and LocalPlayer 1 to away.
- Spawn two 11-player squads (22 players total) from team formations.
- Give each side one human-controlled active player; AI controls the remaining ten.
- Add a team-aware player-switch command that selects the nearest useful teammate, excluding the goalkeeper unless requested.
- Keep the camera and HUD independent for each local player; use split-screen only if the selected presentation needs it. A shared broadcast camera is also an option for a TV couch match.
- Add team-colored HUDs, pause ownership, controller disconnect/reconnect flow, side selection and rematch.
- Validate frame time with all 22 characters, animation, crowd and stadium effects active.

The current project does not yet contain a 22-player team manager, team tactics, player switching, local two-player UI, full input mappings or finished player assets. Existing AI is a ball-chasing prototype and cannot yet run ten tactically coordinated teammates per side.

## PS5 graphics target

Target a stable console presentation with:
- 4K output target and temporal upscaling where required by frame budget.
- High-quality PBR pitch, stadium, goal, ball and kit materials.
- Nanite-ready stadium architecture and high-detail static environment meshes.
- Lumen lighting/reflections only after PS5 performance profiling; provide baked/static fallbacks for expensive scenes.
- Virtual shadow maps or a profiled console shadow solution.
- High-quality player skeletal meshes, facial/kit details, authored animation and cloth simulation.
- Crowd LODs, animation budgets, occlusion, HLODs and distance-based effects.
- 60 FPS as the primary gameplay target; quality settings must be validated on the licensed PS5 development environment.

These are target requirements, not current visual features. The repository currently uses engine primitive shapes for the arena and player figures and has no finished licensed or original stadium/player asset pack. Increasing renderer settings alone cannot create realistic art assets.

## Build and verification gates

- Android/iOS builds require an Unreal 5.4 installation and supported platform toolchains on the configured self-hosted runners.
- PS5 builds require Sony PlayStation Partners approval, confidential PS5 SDK/platform integration, authorized development hardware/runner and valid packaging/signing setup.
- A successful workflow queue or a generated staging directory is not proof of a bootable retail package.
- Do not publish a PS5 package or online P2P mode as working until it has been built and tested on authorized hardware and on real networks.

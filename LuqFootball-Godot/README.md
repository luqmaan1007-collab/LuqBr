# LuqFootball — Godot edition

LuqFootball is a Godot 4.8 3D football prototype for Android and iOS, with desktop controls for development.

## Visual and gameplay update

- Realistic rigged player mesh imported from the public-domain soccerviewer asset set, recoloured for team kits and animated with a procedural bone rig.
- Textured 3D football mesh from the same public-domain asset set.
- Full-size 104 × 68 m pitch with touchlines, halfway line, centre circle, penalty areas, six-yard boxes, penalty spots, arcs, corner arcs and goals.
- Stadium seating, floodlight towers, shadows, filmic environment lighting and a closer player-follow camera.
- On-screen virtual joystick, pass, shoot and sprint controls, plus keyboard input.
- Main menu includes quick match, training ground and direct 1v1 host/join.

## Third-party assets

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The player and ball models are from [soccerviewer](https://github.com/andrewRowlinson/soccerviewer); the repository's third-party notices identify these converted assets as public-domain Unlicense assets derived from Google Research Football / GameplayFootball.

## Build

- Godot 4.8 stable
- Renderer: GL Compatibility
- Android APK and iOS Xcode project are built by GitHub Actions.
- No Unity license or account is required.

## Multiplayer

Direct ENet 1v1 host/join uses UDP port 2456. For internet matches, the host network must permit or forward UDP 2456. There is no matchmaking, relay, or NAT traversal yet.

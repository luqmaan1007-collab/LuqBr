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

## Tactical AI update

- Formation layouts are defined in `Scripts/FootballTacticalAI.gd`: 4-3-3, 4-4-2, 4-2-3-1 and 3-5-2.
- Both teams now spawn into mirrored formation slots rather than a loose grid.
- Outfield AI selects a pressing player, returns supporting players toward formation lanes, attempts forward distribution and shoots when close to goal.
- Goalkeepers track a projected ball crossing point and attempt close-range clearances. This is an early gameplay AI foundation, not a finished goalkeeper animation or save system.
- Automated smoke tests verify formation mirroring and the presence of one goalkeeper per side.

## Known visual limitations

The current build still uses one licensed humanoid source mesh for all outfield players. Appearance tint and small stature variation do not create genuinely different faces, hairstyles or body meshes. The current model set is not yet a multi-player roster. The stadium and crowd are still procedural blockout geometry, and the player animation set is limited to the clips available in the imported model plus the current state-machine fallback. These are explicit remaining tasks, not finished AAA assets.

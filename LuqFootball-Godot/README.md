# LuqFootball — Godot edition

LuqFootball is moving to Godot 4.8 stable using GDScript. The project is independent of Unity and contains no Unity license or account dependency. Godot is open-source and does not require a Unity license, Unity Hub activation, or Unity account to build.

## Project

- Engine: Godot 4.8 stable
- Main scene: `Scenes/Main.tscn`
- Script: `Scripts/Match.gd`
- Renderer: Mobile-compatible GL Compatibility
- CI: GitHub Actions downloads the matching Godot 4.8 export templates and Android SDK automatically
- Targets: Android APK and iOS Xcode project

The current build adds a detailed articulated footballer made from 3D mesh parts, team-colored kits, and procedural idle, run, sprint, and kick motion. It also adds a direct 1v1 ENet host/join flow, client movement replication, server-owned ball physics and scoring, and synchronized score/time/animation state. This is an early playable networking prototype, not a finished FC Mobile-scale game: the player is still a procedural rig rather than a high-fidelity scanned/rigged GLB asset; advanced tackle, pass-specific, goalkeeper, celebration and motion-captured animations remain future work. There is no matchmaking or relay service.

## Build

GitHub Actions builds Android APK and an iOS Xcode project on pushes to `feat/luqfootball-mobile`. No Unity license or Unity secrets are needed.

- Android workflow: `.github/workflows/luqfootball-android.yml`
- iOS workflow: `.github/workflows/luqfootball-ios.yml`

The iOS workflow produces an Xcode project archive. An installable IPA requires Apple signing/provisioning and an Xcode archive/export step. Do not put Apple certificates or passwords in source files.

## Direct 1v1 multiplayer

In the match, Player 1 taps HOST. Player 2 enters the host's reachable IP address and taps JOIN. The game uses UDP port 2456. For players outside the same LAN, the host network must allow/forward UDP 2456; ENet does not provide NAT traversal, a relay, matchmaking, accounts, or invitations. The host simulates the ball and validates kick distance; player movement is currently client-reported and should be hardened with server-side input simulation before public competitive release.

# LuqFootball — Godot edition

LuqFootball is moving to Godot 4.8 stable using GDScript. The project is independent of Unity and contains no Unity license or account dependency. Godot is open-source and does not require a Unity license, Unity Hub activation, or Unity account to build.

## Project

- Engine: Godot 4.8 stable
- Main scene: `Scenes/Main.tscn`
- Script: `Scripts/Match.gd`
- Renderer: Mobile-compatible GL Compatibility
- CI: GitHub Actions downloads the matching Godot 4.8 export templates and Android SDK automatically
- Targets: Android APK and iOS Xcode project

The current prototype creates a 3D pitch, goals, ball physics, player and opponent movement, basic teammate formations, score/time HUD, passing, shooting, sprint, keyboard controls, and touch drag movement. It is an early prototype using generated primitive geometry, not a finished FC Mobile-scale game. Realistic character assets and animation, full 22-player tactical AI, online multiplayer/matchmaking, local controller support, and device testing remain future work.

## Build

GitHub Actions builds Android APK and an iOS Xcode project on pushes to `feat/luqfootball-mobile`. No Unity license or Unity secrets are needed.

- Android workflow: `.github/workflows/luqfootball-android.yml`
- iOS workflow: `.github/workflows/luqfootball-ios.yml`

The iOS workflow produces an Xcode project archive. An installable IPA requires Apple signing/provisioning and an Xcode archive/export step. Do not put Apple certificates or passwords in source files.

# LuqFootball

Native Unreal Engine 5 C++ mobile football game foundation for Android and iOS.

## Current implementation

- Unreal project/module and game/editor targets.
- Replicated physics ball actor. Ball impulses and resets are server-authoritative.
- Replicated authoritative match clock in the game mode.
- Mobile platform targets declared in the project descriptor.

This is an early foundation, not a finished football game. It does not yet include player locomotion, teams, animation assets, touch UI, AI, matchmaking, accounts, or a production backend. No APK or IPA is claimed until an actual Unreal build succeeds.

## Requirements

- Unreal Engine 5.4 source or installed build with Android and/or iOS platform support.
- Android: Android Studio/SDK/NDK versions supported by the selected UE point release.
- iOS: macOS, Xcode, Apple developer signing material for installable distribution.
- A configured project content directory with licensed meshes, animations, stadium assets, input mappings, and maps is still required.

## Local build

Open `LuqFootball.uproject` with Unreal Engine 5.4, generate project files if needed, then build the `LuqFootball` target. Use Unreal's Project Launcher or RunUAT BuildCookRun for device packaging. Engine versions should match the project descriptor.

## GitHub Actions runners

The workflows expect self-hosted runners with Unreal Engine installed and configured. GitHub-hosted runners do not include Unreal Engine, and Epic's engine distribution/source licensing and setup prevent a reliable assumption that a generic runner can install it automatically.

Set runner labels as documented in the workflow files. Android packaging additionally requires the UE-supported Android toolchain. iOS packaging requires a macOS runner with Xcode and configured signing assets. Workflows intentionally fail clearly when prerequisites are missing; they never create dummy APK/IPA files.

## Roadmap

1. Player character movement, ball possession, pass and shot commands, goal volumes and match flow.
2. Touch controls and camera, animation/character pipeline, training and local AI.
3. Team/squad data, menus, save model and offline modes.
4. Dedicated-server networking, matchmaking, friends and server-validated results.
5. Mobile optimization, real device testing, Android/iOS packaging and signing.

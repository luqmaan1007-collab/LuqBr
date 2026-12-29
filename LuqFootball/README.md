# LuqFootball

Native Unreal Engine 5 C++ mobile football game foundation for Android and iOS.

## Current implementation

- Unreal project/module and game/editor targets.
- Replicated physics ball actor. Ball impulses and resets are server-authoritative.
- Replicated authoritative match clock in the game mode.
- Runtime-generated 3D pitch, goal frames, stands, ball, player start, and a basic AI opponent.
- Third-person elevated gameplay camera and primitive 3D player figures. These are temporary engine primitives, not final realistic character models.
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

## Implemented C++ gameplay building blocks

- `AFootballPlayerCharacter`: replicated character movement, touch-stick movement entry point, sprint toggle, pass and shot requests routed through server RPCs, and a basic forward tackle dash.
- `AFootballBall`: replicated physics body with authority-checked impulse and reset methods.
- `AFootballGoal`: server-side ball overlap detection with a one-score guard.
- `AFootballGameState`: replicated home/away score.
- `AFootballAIController`: basic server-side ball pursuit and kick behavior. This is a prototype opponent, not the six requested difficulty levels or tactical team AI.
- `UFootballPlayerCard`: data asset schema for fictional player cards and football attributes.
- `UFootballSquadSave`: local save-game data structure for club, formation, starting lineup, substitutes and earned coins.

The default virtual joystick is enabled. A player can move with the configured axis mappings; touch buttons for pass/shoot/tackle still need a UMG widget. The arena is generated at runtime from Unreal's basic meshes, so it is a blockout stadium rather than a finished realistic stadium. The character exposes `MoveFromTouch`, `SetSprinting`, `PassBall`, `ShootBall` and `Tackle` for a future UMG touch-control widget. The gameplay still needs authored player/stadium meshes, animations, a playable map, a configured GameMode pawn class, and UI assets before it can be launched as a complete match.

## Current technical limitations

- The AI currently pursues the nearest ball and kicks; it does not yet reason about formations, teammates, possession or difficulty.
- Goal actors are single-use triggers and must be reset/replaced when restarting a match.
- The tackle implementation is a short forward movement impulse, not a full tackle animation or possession steal.
- Player cards and squad save types are data foundations; pack opening, chemistry, progression, secure inventory and cloud sync are not implemented.
- There is no production matchmaking, friend service, dedicated server deployment, chat moderation or authoritative account backend in this branch.
- No real 3D assets or cooked game map are included yet.

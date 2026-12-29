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
- `UFootballWorldDatabase`: seeded generator for 300 fictional clubs with 23 generated players each by default.
- `UFootballCareerSave`: local career progression, match statistics, training XP and trophy records.
- `AFootballGoalNet`: constrained physics-node net prototype designed to react to ball impacts.

The default virtual joystick is enabled. A player can move with the configured axis mappings; touch buttons for pass/shoot/tackle still need a UMG widget. The arena is generated at runtime from Unreal's basic meshes, so it is a blockout stadium rather than a finished realistic stadium. The character exposes `MoveFromTouch`, `SetSprinting`, `PassBall`, `ShootBall` and `Tackle` for a future UMG touch-control widget. The gameplay still needs authored player/stadium meshes, animations, a playable map, a configured GameMode pawn class, and UI assets before it can be launched as a complete match.

## Current technical limitations

- The AI currently pursues the nearest ball and kicks; it does not yet reason about formations, teammates, possession or difficulty.
- Goal actors are single-use triggers and must be reset/replaced when restarting a match.
- The tackle implementation is a short forward movement impulse, not a full tackle animation or possession steal.
- Player cards and squad save types are data foundations; pack opening, chemistry, progression, secure inventory and cloud sync are not implemented.
- There is no production matchmaking, friend service, dedicated server deployment, chat moderation or authoritative account backend in this branch.
- No real 3D assets or cooked game map are included yet.


## Newly added systems

- 300 fictional clubs and 6,900 generated player records per default database generation (23 per club). Generation is deterministic by seed and can be called from Blueprint.
- Player career save model with appearances, goals, assists, clean sheets, training progression, overall rating, transfer value and trophies.
- Charged shooting with hold/release power scaling, basic dribbling nudge, sprint, pass, tackle and touch movement entry points.
- A constrained physics-node goal-net prototype. It still needs visual net rendering, tuning and in-game goal attachment.
- A gated PS5 BuildCookRun workflow for a licensed self-hosted PS5 runner. It does not create a retail-ready PS5 .pkg without Sony's platform SDK and packaging/signing environment.

These additions are code foundations and prototypes, not a finished production game. No Unreal compile, Android/iOS package, or PS5 package has been verified in this environment. See Documentation/GAMEPLAY_SYSTEMS.md and Documentation/PS5_SUPPORT.md.


## Offline single-player support

- Local single-player match startup with a built-in AI opponent; the basic match path does not require a network connection.
- Added `UFootballOfflineProfile`, a Game Instance Subsystem that loads and saves career and squad profiles in local Unreal SaveGame slots.
- The 300-club fictional database is generated locally and does not require a server.
- Offline limitations and Blueprint integration are documented in `Documentation/OFFLINE_MODE.md`.
- Cloud saves, online accounts, matchmaking, friends, leaderboards and online purchases still require separate online services and are unavailable offline.


## Offline career and player presentation additions

- Local Unreal SaveGame persistence for an offline career profile, including match statistics, XP, player growth and trophy/club-offer data.
- The career model can generate fictional club offers after a run of strong performances. Offers have a waiting period measured in additional matches before acceptance is enabled; offers can be rejected.
- The active league tier provides an AI difficulty multiplier, and match setup applies it to the AI opponent's decision speed, movement intent and shot power. This is a prototype difficulty curve that needs playtesting and balancing.
- A cloth-wrinkle response component drives a `WrinkleAmount` material scalar from movement speed and acceleration. Real wrinkle visuals require a skeletal character mesh and clothing materials with wrinkle normal/detail maps using that parameter.
- Offline career helpers are available to Blueprint through `UFootballCareerLibrary`. Match result capture and career UI still need to be connected by the game flow.

See `Documentation/OFFLINE_CAREER_AND_CLOTH.md`.


## Multiplayer and PS5 direction

- Added `Documentation/MULTIPLAYER_AND_PS5.md` defining the requested Trystero peer-to-peer room flow, platform boundaries, PS5 two-controller full 11v11 couch mode, and PS5 visual/performance targets.
- Added a high-quality Unreal scalability baseline in `Config/DefaultScalability.ini`.
- Trystero is a JavaScript/WebRTC library, not a native Unreal C++ module or a PS5 networking SDK. The native Unreal gameplay replication bridge and platform-specific networking transport are not implemented yet.
- Two-controller PS5 local 11v11 is a design target only: 22-player spawning, team-aware player switching, tactical teammate AI, local-player UI and controller reconnect are still required.
- The scalability file raises quality group defaults; it does not add realistic assets or prove PS5 performance. No PS5 build or hardware test has been completed.

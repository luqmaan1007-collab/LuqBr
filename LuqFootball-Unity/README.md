# LuqFootball — Unity edition

Unity 6 project for Android and iOS. The Unreal Engine project is retained separately as a historical source snapshot; all active mobile development moves to this Unity project.

## Project

- Unity version: 6000.0.23f1
- Runtime: C#
- Main scene: Assets/Scenes/Main.unity
- Android output: APK
- iOS output: Xcode project (unsigned by default)

The current C# port establishes a procedural 3D pitch, goals, physics ball, player movement, passing, charged shooting, sprint, a basic opponent AI, score and match clock. It is an early playable prototype, not a finished FC Mobile-scale game. Licensed player/stadium assets, animations, complete 22-player tactical AI, online matchmaking and device testing remain to be implemented.

## Build with GitHub Actions

Configure a Unity license secret named `UNITY_LICENSE` in repository Settings → Secrets and variables → Actions. GameCI uses this secret to activate the Unity editor in CI. Do not send license files or account passwords in chat.

- Android: `.github/workflows/luqfootball-android.yml`
- iOS: `.github/workflows/luqfootball-ios.yml`

The iOS workflow produces an Xcode project. An IPA requires Apple signing credentials and a macOS/Xcode archive/export step. The previous Unreal C++ sources are not compiled by Unity.

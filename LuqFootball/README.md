# LuqFootball

Native Unreal Engine 5 C++ football game foundation targeting Android, iOS and an authorized PS5 development environment.

## Platform build pipelines

- Android Shipping APK: `.github/workflows/luqfootball-android.yml`
- iOS signed/unsigned IPA: `.github/workflows/luqfootball-ios.yml`
- PS5 Shipping package: `.github/workflows/ps5-package.yml`

The workflows use dedicated self-hosted Unreal runners. They require a compatible Unreal Engine 5.4 installation and platform toolchains. A successful job must produce the actual requested package file before an artifact is uploaded.

### Android

Requires Linux x64 runner labels `self-hosted, Linux, X64, UnrealEngine5, Android`, with `UE_ROOT`, `ANDROID_HOME`, and `JAVA_HOME` configured. Output artifact: `LuqFootball-Android-APK`.

### iOS

Requires macOS Apple Silicon runner labels `self-hosted, macOS, ARM64, UnrealEngine5, Xcode`, with `UE_ROOT` and Xcode. Apple signing secrets are documented in `Documentation/BUILD_SETUP.md`. Output artifacts are the unsigned IPA and, when signing succeeds and verifies, a separate signed IPA.

### PlayStation 5

Requires Sony PlayStation Partners approval, authorized Prospero SDK access, an Unreal Engine source build with Sony's PS5 platform integration, and a private self-hosted runner labeled `ps5`. Configure `UE_ROOT` and `PS5_SDK_ROOT`. The workflow runs BuildCookRun with package enabled and fails unless Unreal creates a non-empty `.pkg`. This repository cannot provide Sony's confidential SDK or credentials. See `Documentation/PS5_SDK_SETUP.md`.

## Current implementation status

This is an early playable-systems foundation, not a finished production football game. It includes Unreal C++ foundations for the ball, match state, goal trigger, player controller hooks, basic AI, fictional player/team data, offline career saves, and prototype presentation systems. It still needs final player/stadium assets, animations, complete team AI, game menus, touch UI, multiplayer integration and device/console testing.

The PS5 local two-controller 11v11 mode and native Trystero/WebRTC replication bridge remain design/integration work, not completed features. A build workflow does not itself implement gameplay or guarantee a successful package.

No Android APK, iOS IPA or PS5 PKG is claimed as built until a matching workflow completes successfully on its required runner.

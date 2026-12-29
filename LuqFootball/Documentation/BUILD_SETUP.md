# LuqFootball build setup

The project targets Unreal Engine 5.9. The public Unreal Engine source repository makes UE 5.9-and-later source available without linking an Epic account to GitHub. Downloading and using the engine remains subject to Epic's Unreal Engine EULA.

## GitHub-hosted runner requirements

The Android and iOS workflows download the public `release` branch from `https://github.com/UnrealEngine/UnrealEngine` using `curl`, run the engine setup scripts, compile the Unreal Editor, and then package the game. No Unreal Engine GitHub token or `UE_ROOT` secret is used.

A full source build is exceptionally large. The workflows require at least 70 GB free disk space and up to six hours. Standard GitHub-hosted runners commonly do not provide enough free storage for this process; if the storage preflight fails, use an eligible GitHub-hosted larger runner with sufficient disk. The workflows deliberately stop rather than pretending that an engine download alone is a usable engine installation.

## Android

The workflow installs Java 17 and the Android SDK, downloads and builds Unreal Engine, then runs Shipping BuildCookRun. A real APK must exist before the artifact is uploaded.

## iOS

The workflow requires a macOS runner with Xcode, downloads and builds Unreal Engine, and runs Shipping BuildCookRun. It can upload an unsigned IPA without signing credentials.

For signed output, configure these repository Actions secrets:

- `IOS_P12_BASE64`: base64-encoded Apple Distribution certificate (.p12).
- `IOS_P12_PASSWORD`: certificate password.
- `IOS_MOBILEPROVISION_BASE64`: base64-encoded provisioning profile.
- `IOS_TEAM_ID`: Apple Developer Team ID.
- `IOS_BUNDLE_ID`: bundle ID matching the provisioning profile and project.

Never commit signing files or their encoded contents. A signed IPA is uploaded only when signing credentials are present and signature verification succeeds.

## PlayStation 5

The public Unreal Engine source does not include Sony's restricted PS5 platform SDK or Prospero integration. PS5 packaging still requires Sony developer authorization, the confidential Prospero SDK, and an authorized Unreal Engine build with PS5 platform support. No PS5 package can be produced by the public Android/iOS workflows.

See [PS5 SDK setup](PS5_SDK_SETUP.md).

## Running builds

Use Actions -> LuqFootball Android or LuqFootball iOS -> Run workflow. Artifacts appear only after successful packaging. A successful engine source download is not itself proof that the game compiled or packaged.

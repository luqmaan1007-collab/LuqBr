# LuqFootball build runner setup

The project uses Unreal Engine 5.4. GitHub-hosted runners do not include the required Unreal Engine installation, so packaging jobs use dedicated self-hosted runners.

## Android

Register a Linux x64 runner with labels `self-hosted`, `Linux`, `X64`, `UnrealEngine5`, and `Android`.

Install the same Unreal Engine 5.4 build used by the project, plus the Android SDK, NDK and JDK versions supported by that exact engine build. Run Unreal's Android setup script and accept the SDK licenses.

Set runner environment variables:

- `UE_ROOT`: Unreal Engine installation directory.
- `ANDROID_HOME`: Android SDK directory.
- `JAVA_HOME`: supported JDK directory.

The Android workflow runs Shipping BuildCookRun and requires a real APK before uploading `LuqFootball-Android-APK`. No APK is fabricated if packaging fails.

## iOS

Register a macOS Apple Silicon runner with labels `self-hosted`, `macOS`, `ARM64`, `UnrealEngine5`, and `Xcode`.

Install Unreal Engine 5.4 with iOS support and a compatible Xcode release. Set `UE_ROOT`.

Create these GitHub Actions secrets:

- `IOS_P12_BASE64`: base64-encoded Apple Distribution certificate (.p12).
- `IOS_P12_PASSWORD`: password for the certificate.
- `IOS_MOBILEPROVISION_BASE64`: base64-encoded provisioning profile.
- `IOS_TEAM_ID`: Apple Developer Team ID.
- `IOS_BUNDLE_ID`: bundle ID matching the provisioning profile and project.

Example encoding commands:

```bash
base64 -i distribution.p12 | tr -d '\n'
base64 -i profile.mobileprovision | tr -d '\n'
```

Never commit signing files or their encoded contents. Use a provisioning profile for `com.luqbr.luqfootball`, or update the project bundle ID and signing configuration together.

The iOS workflow builds through Unreal on macOS, uploads an unsigned IPA when the build output permits it, and uploads a separately verified signed IPA only when valid signing material is configured and signature verification succeeds. A successful signed export still requires a matching certificate/profile and valid Apple developer configuration.

## PlayStation 5

PS5 packaging requires Sony developer authorization, the confidential Prospero SDK, and an authorized Unreal Engine source build with PS5 platform integration. These cannot be supplied or installed by this repository.

See [PS5 SDK setup](PS5_SDK_SETUP.md). Register a private self-hosted runner with label `ps5` and configure `UE_ROOT` and `PS5_SDK_ROOT`. The PS5 workflow runs Shipping BuildCookRun and fails unless a real `.pkg` is produced. It does not claim that a package is certified or retail-ready.

## Running builds

Use Actions -> the LuqFootball Android, iOS, or PS5 workflow -> Run workflow. Android and PS5 also run on pushes affecting `LuqFootball/` on `feat/luqfootball-mobile`.

A queued workflow means GitHub has not assigned a matching runner. It is not evidence that the game compiled. Artifacts appear only after a successful packaging job.

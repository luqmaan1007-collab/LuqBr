# LuqFootball build runner setup

The project uses Unreal Engine 5.4. The GitHub-hosted runners do not include Unreal Engine, so packaging jobs target dedicated self-hosted runners.

## Android runner

Register a Linux x64 self-hosted runner with all labels:

- `self-hosted`
- `Linux`
- `X64`
- `UnrealEngine5`
- `Android`

Install the exact Unreal Engine 5.4 build used by the project, the UE-supported Android Studio/SDK/NDK toolchain, Java, and command-line build tools. Configure runner environment variables:

- `UE_ROOT`: absolute path to the Unreal Engine installation.
- `ANDROID_HOME`: Android SDK path.
- `JAVA_HOME`: supported JDK path if not configured globally.

Run Unreal's Android setup scripts and accept SDK licenses before registering the runner as ready.

## iOS runner

Register a macOS Apple Silicon self-hosted runner with labels:

- `self-hosted`
- `macOS`
- `ARM64`
- `UnrealEngine5`
- `Xcode`

Install Unreal Engine 5.4 with iOS support and a compatible Xcode release. Set `UE_ROOT` to the engine directory. The runner must have access to the project and enough disk space for cooked iOS assets.

## iOS repository secrets

In GitHub repository Settings -> Secrets and variables -> Actions, create:

- `IOS_P12_BASE64`: base64-encoded Apple Distribution .p12 file.
- `IOS_P12_PASSWORD`: password for that .p12.
- `IOS_MOBILEPROVISION_BASE64`: base64-encoded provisioning profile.
- `IOS_TEAM_ID`: Apple Developer Team ID.
- `IOS_BUNDLE_ID`: must match the provisioning profile and project bundle identifier.

Example encoding commands:

```bash
base64 -i distribution.p12 | tr -d '\n'
base64 -i profile.mobileprovision | tr -d '\n'
```

Paste the output into the corresponding GitHub secrets. Never commit the original files or their encoded contents. Use a provisioning profile whose App ID matches `com.luqbr.luqfootball`, or update the project identifier and secret together.

The iOS workflow imports the certificate into a temporary keychain, installs the provisioning profile, verifies signed output when available, creates a separate unsigned IPA, and removes temporary keychain files. A successful signed export still requires a valid certificate/profile pair and a correctly configured Unreal iOS packaging environment.

## Triggering builds

Push changes to `feat/luqfootball-mobile`, or use Actions -> LuqFootball Android / LuqFootball iOS -> Run workflow.

A queued job means GitHub has not assigned a matching self-hosted runner yet. It is not evidence that the game compiled. An artifact is only available after the relevant packaging job completes successfully.

# Build outputs

The iOS workflow builds the simulator target and an unsigned device app. It packages the device app into `DojoMaster-unsigned.ipa` and uploads it as a GitHub Actions artifact. An unsigned package cannot be installed on a physical iPhone. A signed export requires an Apple distribution certificate and matching provisioning profile.

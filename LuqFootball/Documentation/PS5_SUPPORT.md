# PlayStation 5 support

PS5 packaging is not available from this repository alone. It requires an approved PlayStation Partners developer account, Sony's confidential PS5 SDK and platform toolchain, a licensed Unreal Engine console platform integration, registered developer hardware, and Sony packaging/signing credentials.

The ps5-package workflow is gated to a self-hosted runner labelled ps5 and expects UE_ROOT to point to a compatible Unreal installation with Sony's PS5 platform support installed. It can run Unreal BuildCookRun when those prerequisites are supplied. Final package generation, signing, entitlement and submission must follow Sony's official SDK tools and developer documentation. The workflow never fabricates a .pkg when the SDK is absent.

Do not upload Sony SDK files, keys, package certificates, or proprietary platform binaries to GitHub Actions artifacts or repository storage.
# LuqController Remote Play integration

LuqController now vendors the Chiaki-ng source as a Git submodule at `third-party/chiaki-ng` and configures the Android build to compile its Android JNI/native Remote Play engine for ARM64.

Upstream project: https://github.com/chiaki-ng/chiaki-ng
Pinned upstream revision: def191b43e20712294dea77eab97b6696a145924
License: AGPL-3.0-or-later, with the upstream project's additional OpenSSL permissions. See `third-party/chiaki-ng/COPYING` and `third-party/chiaki-ng/LICENSES`.

The Android build includes the upstream `com.metallic.chiaki.lib` Kotlin/JNI API and a LuqController session adapter. This is the native engine integration layer; console discovery, PS5 registration/account linking, streaming surface UI, and wiring the football controls to an authenticated session still need to be completed and tested before the app can connect to a console.

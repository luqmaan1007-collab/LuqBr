# ENGCODE mobile SDK contracts

These are target-specific bindings to native platform APIs. They are not emulators of Android or iOS, and the platform frameworks remain responsible for their operating-system services.

## Android target

Planned binding layers:
- Android application lifecycle, activities and intents.
- Kotlin/JVM interoperability for framework APIs.
- JNI/NDK ABI for native ENGCODE runtime calls.
- Android views and Compose hosting adapters.
- OpenGL ES and Vulkan rendering adapters where supported.
- Android audio, input, sensors, storage and permission APIs.
- APK/AAB packaging, manifest generation and signing integration.

Build and test requirements: Android SDK/NDK toolchain, emulator tests, and at least one physical ARM64 device test before a release is marked supported.

## iOS target

Planned binding layers:
- Swift and Objective-C interoperability.
- UIKit/SwiftUI hosting adapters.
- Metal rendering and audio-session adapters.
- iOS lifecycle, touch, sensors, files and permission APIs.
- Xcode project generation, provisioning and IPA packaging.

Build and test requirements: macOS with Xcode, simulator tests, code signing, and physical-device validation. iOS does not permit arbitrary third-party operating systems to replace iOS on ordinary iPhones/iPads.

## Shared ENGCODE API

The same ENGCODE application-facing API should expose portable concepts (window, view, event, file, audio, image, scene, input, network request). Platform-specific functionality must be explicit and report unsupported operations at compile time or runtime; it must never silently translate an iOS API into an incompatible Android API.

# ENGCODE OS (ARM64)

ENGCODE OS is an ARM64 desktop operating-system project. The Linux kernel is the hardware/driver layer; the user-facing shell, desktop, system applications, settings, package manager, and game/application APIs are intended to be implemented in ENGCODE.

## Current milestone

Milestone 1 adds the first native framebuffer desktop foundation on top of the ARM64 boot image. It is not yet a complete desktop OS.

- Linux kernel + BusyBox userspace provide the initial boot and hardware foundation.
- The ENGCODE compiler is cross-compiled for Linux ARM64 and included as a system tool.
- A small ENGCODE welcome application and the native framebuffer desktop service are installed in the root filesystem.\n- The desktop draws a Liquid Glass-inspired shell, dock and navigable launcher/settings/files/system views; evdev keyboard shortcuts switch views.
- The build creates a UEFI ARM64 ISO and fails if it exceeds 100 MiB.
- The first desktop build targets Linux fbdev over the QEMU virtio-GPU display path. It is a framebuffer shell foundation, not a production GPU compositor. Full window management, touch interaction, complete applications, browser and ENGCODE-native graphics APIs remain later milestones.

## Build

Run the GitHub Actions workflow **ENGCODE OS ARM64** using `workflow_dispatch`, or push changes under `engcode/os/**` and `.github/workflows/engcode-os-arm64.yml`.

The workflow downloads Buildroot, builds its AArch64 QEMU-virt baseline, cross-compiles ENGCODE, assembles an ARM64 UEFI ISO, checks its size, and uploads it as an artifact.

## Platform strategy

- Linux ARM64: primary OS target. The Linux kernel supplies scheduling, memory management, device drivers, filesystems, networking, and security primitives.
- Android: ENGCODE Android SDK bindings will target Kotlin/JNI/NDK and Android system APIs. Android libraries are not interchangeable with Linux desktop libraries.
- iOS: ENGCODE iOS SDK bindings will target Swift/Objective-C interoperability, UIKit/SwiftUI hosting, and Metal. Final app packaging/signing requires macOS and Xcode. iOS itself cannot be run as a guest OS on this Linux image.

## Size budget

The ISO build enforces 100 MiB (104,857,600 bytes). The initial image deliberately excludes a full browser engine, large desktop toolkit, and heavyweight game assets. A modern browser engine is a separately packaged component; it must not be falsely represented as included in this minimal ISO.

## Milestones

1. ARM64 UEFI boot image, kernel, minimal rootfs, ENGCODE CLI and boot smoke test.
2. ENGCODE system APIs: processes, files, IPC, permissions, services, input and display.
3. Native graphics backend and Liquid Glass compositor/window manager.
4. ENGCODE desktop shell, dock, control centre, settings, notifications and file manager.
5. Application runtime for `.eng` and versioned `.engb` game bundles.
6. Browser application backed by a real standards-capable browser engine.
7. Android and iOS SDK adapters, sample apps, packaging and device tests.

A milestone is complete only when its code and automated tests exist. A design document or library catalog entry alone does not count as an implementation.

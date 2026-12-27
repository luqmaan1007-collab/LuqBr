# Build notes

The workflow creates a generic Debian Trixie ARM64 live ISO. It does not create signed firmware for a particular phone. Installable firmware requires a supported device tree, kernel configuration, bootloader chain, partition layout, modem firmware and hardware-specific drivers.

The live desktop is based on XFCE and GTK3 rather than a full mobile compositor so it can run on low-memory devices. The BreezeOS launcher is touch-friendly and supports mouse and keyboard.

The file-open helper is available as `breeze-open FILE`. EXE uses Wine, AppImage executes after setting its executable bit, APK delegates to Waydroid, image formats open in Ristretto, and other files use the desktop MIME handler. Install only software from sources you trust.

Waydroid requires a compatible kernel and binder support. On many ARM64 phones, device integration is not available from a generic ISO. The workflow does not claim that Waydroid is running just because the APK handler exists.

# BreezeOS Mobile

BreezeOS Mobile is an ARM64 Debian live-system project with a touch-friendly, iOS-inspired desktop shell, XFCE session, LightDM login, NetworkManager, Bluetooth tools, camera utility, file manager, browser, Flatpak and Wine support.

## Hardware reality

The minimal desktop is tuned for low-memory ARM64 systems. 512 MB is a minimum experiment target, not a guarantee: a graphical desktop plus a modern browser can exceed it. Android apps through Waydroid require a compatible Linux kernel with binder support, working graphics acceleration and substantially more memory; Waydroid is not enabled by default and cannot be promised on 512 MB. Windows programs through Wine depend on CPU architecture and application compatibility. AppImage files must match the device architecture. iOS IPA files are not supported.

## Build

The GitHub Actions workflow builds an ARM64 Debian live ISO and uploads it as an artifact. The ISO is a generic ARM64 live image, not a vendor-specific phone firmware image. Real phone booting needs device-specific kernel, device tree, firmware, bootloader and partition integration.

## Included

- LightDM user login and XFCE session
- Firefox ESR browser, Thunar file manager, Ristretto image viewer
- NetworkManager, Bluetooth tools, ModemManager, audio and power controls
- Flatpak and Wine packages
- Camera utility (guvcview)
- File-open helper for EXE, AppImage, APK, PNG and JPG
- Breeze Store launcher linking to Flathub discovery

The first boot account is created through the normal live-session login flow. Do not ship a shared default password on an installed device.

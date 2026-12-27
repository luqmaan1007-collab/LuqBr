# BreezeOS Raspberry Pi images

This project uses the Raspberry Pi Foundation's pi-gen image builder to produce SD-card images with Raspberry Pi boot firmware and partition layout, rather than treating a generic ARM ISO as a Pi image.

The CI workflow builds both upstream pi-gen architectures:
- 64-bit ARM image from the `arm64` branch for newer 64-bit-capable boards.
- 32-bit ARM image from the `master` branch for broad compatibility, including legacy ARMv6 boards.

The two image families are intended to cover Raspberry Pi 1, Zero, Zero 2, 2, 3, 4 and 5 generations. This is a target matrix, not a claim that every board revision and peripheral has been physically validated. Camera, Wi-Fi, Bluetooth, touchscreen, GPU acceleration and power management vary by model and need testing on the exact hardware.

No shared default password is embedded. The first-boot console setup asks the owner to set a password for the initial `breeze` account before SDDM starts. The custom SDDM theme provides the graphical login screen, and Users & Accounts creates additional local accounts.

The image includes a lightweight XFCE base and BreezeOS launcher. A 512 MB board may run the base desktop with a reduced workload; browser, Wine, camera, Flatpak and Android virtualization can exceed available RAM. Waydroid is not included in the Raspberry image because kernel binder support and memory requirements are not consistent across Raspberry Pi models.

## Build artifacts

Open GitHub Actions and download either `BreezeOS-Raspberry-armhf` or `BreezeOS-Raspberry-arm64`. Flash the resulting image to an SD card using Raspberry Pi Imager or another image writer. Back up the SD card first.

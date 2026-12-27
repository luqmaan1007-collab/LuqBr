# BreezeOS Raspberry Pi images

This project uses the Raspberry Pi Foundation's pi-gen image builder to produce SD-card images with Raspberry Pi boot firmware and partition layout, rather than treating a generic ARM ISO as a Pi image.

The CI workflow builds both upstream pi-gen architectures:
- 64-bit ARM image for newer 64-bit-capable boards.
- 32-bit ARM image for broader legacy compatibility.

These are separate compatibility paths, not a guarantee that every board revision and peripheral works. Raspberry Pi 1 and original Zero use ARMv6 and need board-specific validation; camera, Wi-Fi, Bluetooth, touchscreen, GPU acceleration and power management also vary by board. Test the image on each exact model before calling it supported.

No shared default password is embedded. The first-boot account is named `breeze`; set its password locally before normal login. The custom SDDM theme provides the login screen, and Users & Accounts creates additional local accounts.

The image includes a lightweight XFCE base and BreezeOS launcher. A 512 MB board may run the base desktop with a reduced workload; browser, Wine, camera, Flatpak and Android virtualization can exceed available RAM. Waydroid is not included in the Raspberry image because kernel binder support and memory requirements are not consistent across Raspberry Pi models.

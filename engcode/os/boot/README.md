# ARM64 boot image

The first boot target is the QEMU `virt` ARM64 machine using UEFI firmware. The image contains:
- AArch64 Linux kernel image.
- Compressed BusyBox initramfs.
- ENGCODE ARM64 CLI and first-boot ENGCODE sample.
- ARM64 UEFI GRUB loader.

This is a developer boot image, not yet a general-purpose installer. The CI host extracts the ARM64 GRUB EFI modules separately so it can assemble the ARM64 loader while running on an x86-64 GitHub runner. Hardware support depends on the Linux kernel configuration and the target device's firmware/device tree. The CI workflow enforces the 100 MiB ISO ceiling.

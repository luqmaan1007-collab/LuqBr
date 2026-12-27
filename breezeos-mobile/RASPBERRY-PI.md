# Raspberry Pi support

BreezeOS is adding a dedicated Raspberry Pi build path. Raspberry Pi models are not one interchangeable hardware target: CPU generation, 32/64-bit support, boot ROM, EEPROM, device tree, graphics, Wi-Fi and firmware vary.

## Intended targets

- Raspberry Pi 3, 4 and 5: 64-bit ARM image path.
- Raspberry Pi 2: depends on board revision and 64-bit CPU capability; 32-bit fallback requires a separate kernel build.
- Raspberry Pi Zero 2 W: 64-bit capable, but memory is very limited.
- Raspberry Pi 1, original Pi Zero and older ARMv6 boards: not yet claimed as supported; they need a separate ARMv6 kernel/image and boot testing.

A generic ARM64 live ISO is not a Raspberry Pi SD-card image. The Pi workflow must produce and test a raw image with a compatible kernel, firmware, device trees, boot partition and root filesystem. HDMI, touchscreen, camera, Wi-Fi, Bluetooth and power management must be validated on each model.

The 512 MB goal is a minimal configuration target, not a guarantee that a browser, camera preview, Wine or Android containers fit in memory. Waydroid is especially unsuitable for many low-memory Pi boards.

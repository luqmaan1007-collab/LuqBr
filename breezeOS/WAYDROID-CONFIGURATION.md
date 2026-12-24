# Waydroid on breezeOS

Waydroid is installed after the OS boots, from its official maintained Debian/Ubuntu repository. It is not a preloaded Android system image.

1. Connect to the internet.
2. Run `sudo /usr/local/sbin/breezeos-waydroid-setup`.
3. As the normal desktop user run `waydroid init`.
4. Log out and choose **breezeOS Wayland** at the login screen.
5. Run `waydroid session start`, then `waydroid show-full-ui`.
6. Install APK files with `breezeos-install-apk /path/to/app.apk`.

Waydroid requires binder/binderfs and Android container support in the host Linux kernel, plus compatible graphics and Wayland. Some VMs, kernels, Secure Boot setups and GPUs need additional configuration. Hardware testing is required.

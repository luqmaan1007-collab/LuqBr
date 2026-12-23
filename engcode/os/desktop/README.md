# ENGCODE native display and Liquid Glass desktop

This milestone adds a native Linux display process. It renders directly to /dev/fb0; it does not use a browser, WebView, X11 or remote desktop.

## Implemented foundation
- ARM64 framebuffer discovery through Linux fbdev ioctls and shared framebuffer memory.
- 16-bit and 32-bit framebuffer pixel output.
- Rounded desktop panels, floating dock, window surface and compact bitmap text.
- Keyboard navigation through Linux evdev: 1 opens launcher, 2 settings, 3 file manager, 4 system information, Esc returns to desktop.
- Init script starts the display process when /dev/fb0 exists.
- Kernel fragment enables virtio GPU DRM/fbdev and evdev for QEMU ARM64.

## Honest implementation boundary
The low-level renderer and Linux device adapter are currently a small Go system service because the existing ENGCODE compiler does not yet support graphics, device I/O, structs or event loops. The desktop UI and app APIs are intended to migrate to ENGCODE as those language features are implemented. This is a native framebuffer process, not yet a full GPU-accelerated compositor: blur is approximated with translucent surfaces, and there is no multi-window drag/resize, touch gesture system or production accessibility stack.

Launcher, settings and file manager are first navigable shell views, not complete applications. .eng execution is still the existing console runtime. Those remain follow-on implementation work.

## Controls
- 1: app launcher
- 2: settings
- 3: file manager
- 4: system information
- Esc: desktop

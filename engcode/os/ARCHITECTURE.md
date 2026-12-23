# ENGCODE OS architecture

## Trust and execution boundaries

The Linux kernel owns hardware access and privileged resource management. ENGCODE system services run as ordinary processes and request kernel services through documented system interfaces. The desktop and apps must not run as root.

## Planned process model

- `engcode-init`: service supervisor and session bootstrap.
- `engcode-display`: display discovery and compositor.
- `engcode-shell`: desktop shell, dock, app launcher and control centre.
- `engcode-settings`: settings application.
- `engcode-files`: file manager and storage browser.
- `engcode-browser`: browser frontend using a separately packaged standards-compliant engine.
- `engcode-apphost`: validates manifests, permissions and launches ENGCODE apps.
- `engcode-gamehost`: game lifecycle, input, audio, graphics and controller services.

These are planned service boundaries, not claims that these executables already exist.

## Application formats

### `.eng`

Human-readable ENGCODE source. The OS app manager will validate the manifest, check supported language/runtime features, and compile or execute the app for the selected target.

### `.engb`

A versioned binary bundle for games. The bundle will contain a manifest, target/runtime requirements, compiled program payload, assets, and integrity metadata. It is not a renamed source file. The loader must reject unsupported versions, malformed lengths, path traversal, and invalid signatures/hashes. The exact binary ABI will be versioned before stable releases.

## Graphics and Liquid Glass

The compositor will use a native GPU backend with:
- rounded window surfaces, blur/translucency and layered materials;
- shadows, depth, smooth transitions and reduced-motion settings;
- dock, app switcher, notification centre and control centre;
- touch, mouse, keyboard and controller input;
- scaling, accessibility, focus navigation and high-contrast mode.

Liquid Glass is a visual design direction. It does not imply Apple proprietary code or Apple platform compatibility.

## Browser

The browser frontend and browser engine are separate components. A genuine modern browser needs a maintained HTML/CSS/JavaScript engine, TLS, certificate validation, sandboxing, downloads, cookies, storage, and security updates. The 100 MiB base ISO will not pretend to contain Chromium or WebKit if they are not actually present. The browser will be delivered as an optional system package once the ARM64 engine and sandbox integration are tested.

## Security requirements

- Apps run unprivileged by default.
- Explicit permissions for filesystem, camera, microphone, location and network.
- No arbitrary package install scripts running as root.
- Verify package hashes and signatures before installation.
- Validate `.engb` archive paths and lengths before extraction.
- Browser renderer processes are isolated from the shell and system services.

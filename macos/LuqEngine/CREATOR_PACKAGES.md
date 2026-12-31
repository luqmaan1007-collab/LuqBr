# Lino creator package formats

This document defines the package formats used by Lino. Every project is validated from its `project.lino` JSON manifest before it is opened.

## Starter projects

A distributable starter project is a ZIP archive with the `.lino` file extension. It must contain exactly one valid `project.lino` at the archive root or inside one top-level project folder. Lino imports it by extracting the archive and validating the manifest.

Example:

```text
MyStarter.lino
└── MyStarter/
    ├── project.lino
    ├── Scenes/
    │   └── Main.luqscene
    ├── Scripts/
    ├── Assets/
    ├── CMakeLists.txt
    └── README.md
```

The `.lino` extension identifies a Lino project archive; the archive contents use ZIP format.

## Plugin packages

A plugin is distributed as a ZIP file containing a root `lino-plugin.json` manifest and a `Plugin/` source directory. The manifest declares its stable identifier, version, minimum Lino version, entry point, permissions and supported languages.

Supported plugin source and configuration formats:
- JavaScript: `.js`, `.mjs`
- JSON: `.json`
- C: `.c`, `.h`
- C++: `.cpp`, `.cc`, `.cxx`, `.hpp`, `.h`

Example:

```text
MyPlugin.zip
├── lino-plugin.json
├── README.md
└── Plugin/
    ├── index.js
    ├── settings.json
    └── native/
        ├── plugin.c
        └── plugin.cpp
```

Plugins must declare permissions and may not silently execute arbitrary code during installation. Native C/C++ extensions require a compatible build toolchain and platform-specific binaries or source build instructions.

## 3D asset packages

A 3D asset package is a ZIP file containing a root `lino-asset.json` manifest and the model files. Lino accepts glTF 2.0 `.gltf` and binary glTF `.glb` model content. A glTF package must include all referenced buffers and textures using relative paths.

Example:

```text
SciFiCrate.zip
├── lino-asset.json
├── model.glb
├── preview.png
└── LICENSE.txt
```

## Validation rules

- Reject path traversal, absolute paths, duplicate package identifiers and malformed JSON.
- Reject packages with missing manifests or missing referenced files.
- Keep package extraction inside Lino's managed install directory.
- Show author, version, licence, file types and requested permissions before installation.
- Do not execute plugin code or load native libraries until the user explicitly enables the plugin.

## Publishing and global discovery

A global marketplace requires a public registry service, durable package storage, publisher authentication, moderation/reporting, versioning and download integrity checks. The current Lino repository does not yet contain that production service. The AI Assistant package centre is separate from the marketplace; it creates local connection bundles and does not publish user content. Do not treat local files or unreviewed uploads as globally published items.

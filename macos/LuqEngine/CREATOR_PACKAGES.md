# Lino creator packages

Lino creator downloads use ZIP containers with strict manifests. Lino must validate every package before import. A starter project is a ZIP archive whose filename ends in `.lino`; it must contain a valid `project.lino` manifest.

## 1. Create a starter project (.lino)

1. In Lino Dashboard choose **Create Project**.
2. Build your scene, scripts and assets inside that project.
3. Save the project and confirm that `project.lino` exists at the project root.
4. Choose **Package** in the editor and export the project archive with the `.lino` extension.
5. Test the archive by importing it into a separate Lino project location.

Required structure:

```text
MyStarter.lino
└── MyStarter/
    ├── project.lino
    ├── Scenes/Main.luqscene
    ├── Scripts/
    ├── Assets/
    └── README.md
```

The archive may also place `project.lino` directly at its root. There must be exactly one project manifest. Lino rejects archives without it, malformed manifests, path traversal and files that escape the extraction directory.

Minimal manifest:

```json
{
  "format": "lino-project",
  "version": 1,
  "name": "MyStarter",
  "engine": "Lino",
  "package": {
    "identifier": "com.example.mystarter",
    "version": "1.0.0",
    "entryScene": "Scenes/Main.luqscene"
  }
}
```

## 2. Create a plugin (.zip)

A plugin is a ZIP archive with `lino-plugin.json` at its root and source files in `Plugin/`.

```text
MyPlugin.zip
├── lino-plugin.json
├── README.md
├── LICENSE.txt
└── Plugin/
    ├── index.js
    ├── settings.json
    └── native/
        ├── plugin.c
        └── plugin.cpp
```

Example manifest:

```json
{
  "format": "lino-plugin",
  "version": 1,
  "id": "com.example.myplugin",
  "name": "My Plugin",
  "author": "Your Name",
  "pluginVersion": "1.0.0",
  "minimumLinoVersion": "1.0.0",
  "entry": "Plugin/index.js",
  "languages": ["javascript", "json", "c", "cpp"],
  "permissions": ["project.read", "scene.read"],
  "description": "Describe what the plugin adds."
}
```

Supported source and configuration types:
- JavaScript: `.js`, `.mjs`
- JSON: `.json`
- C: `.c`, `.h`
- C++: `.cpp`, `.cc`, `.cxx`, `.hpp`

JavaScript is the intended plugin entry language. JSON stores settings and metadata. C/C++ sources are native extension sources and require a compatible compiler, ABI and platform build instructions. Merely including native source does not make it executable. Plugins must list requested permissions and provide installation/usage instructions.

## 3. Create a 3D asset package (.zip)

A 3D asset archive contains `lino-asset.json` at its root plus one or more glTF 2.0 models.

```text
SciFiCrate.zip
├── lino-asset.json
├── model.glb
├── preview.png
└── LICENSE.txt
```

Example manifest:

```json
{
  "format": "lino-asset",
  "version": 1,
  "id": "com.example.scificrate",
  "name": "Sci-Fi Crate",
  "author": "Your Name",
  "assetVersion": "1.0.0",
  "model": "model.glb",
  "license": "CC-BY-4.0",
  "description": "A modular sci-fi storage crate."
}
```

Supported model formats are glTF 2.0 `.gltf` and binary glTF `.glb`. A `.gltf` package must include every referenced buffer and texture using safe relative paths. Include a preview and a licence/attribution file.

## 4. Validate before sharing

- Keep the matching manifest at the ZIP root.
- Use unique reverse-domain IDs and semantic versions.
- Include author, description and licence information.
- Never include passwords, API keys, private certificates or personal data.
- Avoid absolute paths, `..` path traversal, symlink escapes and duplicate IDs.
- Include all referenced models, buffers, textures and other dependencies.
- Test installation in a disposable project before distributing.
- Plugins must not execute or load native libraries during installation. The user must explicitly enable them after reviewing permissions.

## 5. Publish and discover

A package ZIP is not globally published merely because it exists on disk or is copied into a project. Global search must only show packages that have been accepted into Lino's public catalogue. A production catalogue needs publisher authentication, package storage, moderation/reporting, version history, integrity hashes and a public search API.

**Current implementation status:** Lino defines the project, plugin and asset package formats, and can create project archives. The global public catalogue, in-app plugin/asset search, publisher upload/review service and one-click marketplace installation are not yet connected. Do not label a local ZIP as globally published. These services must be deployed before global publishing and discovery can be enabled.

## 6. AI assistant connection packages

Open **AI Assistant** inside a project to create a Claude Desktop `.mcpb` bundle or a ChatGPT Desktop / Codex MCP ZIP. The selected project must have a valid `project.lino`. Follow the README included in the downloaded package.

The current MCP server edits project files and the serialized main scene. The separate C++ Studio watches the scene file and reloads it. This is not yet a full in-memory editor API: viewport inspection, direct gizmo manipulation, mesh editing, animation timeline and play/stop control are not exposed through MCP.

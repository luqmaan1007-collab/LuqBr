# Creating a Lino game project

A Lino project is a folder containing a root `project.lino` JSON manifest. ZIP import works when the archive contains this manifest at its root or inside one top-level project folder.

## 1. Create a project

Open Lino and choose **Create Project**. Lino creates the project folder and starter content:

```text
MyGame/
  project.lino
  CMakeLists.txt
  README.md
  GAME_DESIGN.md
  ASSET_LICENSES.md
  Scenes/
    Main.luqscene
  Scripts/
    PlayerController.cpp
    LinoGame.cpp
  Assets/
    README.md
    Imported/
  Materials/
  Build/
```

## 2. The project.lino manifest

The manifest is UTF-8 JSON. New manifests use `format` and integer `version: 1`. The current supported schema is version `1`; an explicit unsupported or malformed version is rejected without opening or rewriting the project. For backwards compatibility, older manifests with a recognized Lino marker but no version (or no format marker) are read as legacy version 1. Lino does not yet migrate explicit older/newer versions automatically. Keep the format marker, version, package identifier and entry scene:

```json
{
  "format": "lino-project",
  "version": 1,
  "name": "MyGame",
  "engine": "Lino",
  "package": {
    "identifier": "com.example.mygame",
    "version": "1.0.0",
    "entryScene": "Scenes/Main.luqscene"
  },
  "rendering": {
    "pipeline": "pbr",
    "toneMapping": "aces",
    "shadows": true
  },
  "gameplay": {
    "entryScene": "Scenes/Main.luqscene",
    "fixedUpdateHz": 60
  }
}
```

Use a unique reverse-DNS package identifier. Paths are relative to the project folder.

## 3. Scene files

Scene files use the `.luqscene` extension and JSON with `format: "luqscene"`, integer `version: 1`, and an `objects` array. Lino Studio validates the scene structure before replacing the active scene, and saves scene JSON through a temporary file plus replacement so an interrupted write does not truncate the last saved scene. The editor starter scene supports cameras, directional/point lights, built-in meshes, characters and trigger placeholders. Built-in mesh names include `builtin:plane`, `cube`, `sphere`, `cylinder`, `cone`, `torus` and `capsule`.

Example object:

```json
{
  "id": "player",
  "name": "Player",
  "type": "character",
  "position": [0, 1, 0],
  "rotation": [0, 0, 0],
  "scale": [1, 1, 1]
}
```

The current preview reads `Scenes/Main.luqscene`. Other scene files can be created and edited, but scene switching and full gameplay scripting are still being developed.

## 4. Multiple files and source code

Use **Files → New File** and enter a relative path such as `Scripts/Enemy.cpp`, `Scripts/UI.cs` or `Data/levels.json`. Create folders as needed. Open a file in the Code tab, edit it and press Save. Files are written into the project folder; they remain there when Lino closes.

Current native build paths:
- C++20 with a root `CMakeLists.txt` and an installed CMake/compiler.
- C# with a `.csproj` and an installed .NET SDK.
- Swift Package projects with `Package.swift`.

The text editor does not yet include a language server, debugger or automatic hot reload. C++ and C# source is compiled by the selected build toolchain; it is not automatically executed inside the SceneKit preview.

## 5. Preview controls

Choose **Preview** to load the main scene into the interactive SceneKit viewport. Click the viewport to focus it. Use WASD or arrow keys to move the player capsule and Space to jump. Drag with the mouse to orbit the preview camera. These are editor preview controls; they do not yet execute arbitrary C++/C# gameplay code or provide a complete game runtime.

## 6. Import and share a project ZIP

Include the complete project folder and its `project.lino` manifest. Do not include `.git`, build caches, DerivedData or generated binaries unless you intentionally need them. ZIP the project folder, then use **Open / Import ZIP**. Lino extracts the archive and searches for `project.lino`.

## 7. AI-assisted development

Build the MCP server with `swift build -c release` from `macos/LuqEngine`. Configure ChatGPT or Claude to launch `.build/release/luqengine-mcp` with `LUQENGINE_WORKSPACE` set to the project directory. The server can inspect, read, create, write and patch project files, scaffold scenes and run allowlisted validation tasks. Workspace access is limited to the configured project root; do not expose it publicly without authentication.

## Current limitations

Lino is an early-stage engine. The SceneKit preview supports the basic scene primitives and keyboard-driven player capsule. It does not yet execute native gameplay code, provide complete scene graph serialization, support full glTF animation/material conversion, or export one unchanged game project to all target platforms. Treat build success as compilation of the selected project, not proof of complete game runtime compatibility.

## Stability and diagnostics

The macOS editor writes a bounded diagnostic log to `~/Library/Application Support/Lino/Logs/editor.log`. The log records editor actions and build output that pass through the editor logger; it is not a crash dump and cannot capture every native crash. Studio project and scene writes use temporary files and replacement, and unsupported manifest or scene versions are rejected. Automated project-format tests run through CTest in the Studio build jobs.

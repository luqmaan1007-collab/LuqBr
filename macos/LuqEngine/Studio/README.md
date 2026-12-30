# Lino Studio

Lino Studio is the cross-platform C++ desktop editor target. It builds on Windows, macOS and Linux and provides a real-time 3D viewport, scene hierarchy, primitive mesh creation, object transforms, material color editing, scene persistence and OBJ export.

## Build

```sh
cmake -S Studio -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
```

CMake downloads raylib 5.5 at configure time. Windows builds produce `LinoStudio.exe`. macOS and Linux builds produce the native LinoStudio executable.

## Controls

- Right mouse drag: orbit camera
- Mouse wheel: zoom
- 1–6: create cube, sphere, cylinder, cone, torus or plane
- G / R / S: move, rotate or scale mode
- X / Y / Z: select transform axis
- Arrow keys: apply the active transform
- Shift: finer transform increments
- D: duplicate selected object
- Delete: remove selected object
- C: assign a random material color
- F5: save scene
- F6: export selected mesh as OBJ
- F1: help

Projects use the shared `project.lino` manifest and save the scene to `Scenes/Main.linoscene`.

This editor target is the cross-platform foundation. It does not yet provide feature parity with the macOS SwiftUI editor, a complete polygon modelling toolset, animation authoring, node materials, or a production AAA runtime.

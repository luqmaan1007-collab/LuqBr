# Lino Studio

Lino Studio is the cross-platform C++ desktop editor target. It builds on Windows, macOS and Linux and provides a real-time 3D viewport, scene hierarchy, primitive mesh creation, object transforms, material color editing, scene persistence, OBJ/glTF/GLB/IQM import, OBJ export and vertex-level mesh editing.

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
- TAB: toggle mesh editing
- In mesh mode, click a visible vertex, choose X/Y/Z and use arrow keys to move it; hold Shift for fine movement
- In mesh mode, click a face to select it; E extrudes, I insets, B bevels, U subdivides the mesh and P generates planar UV coordinates
- F6: export selected mesh as OBJ
- F1: help

Projects use the shared `project.lino` manifest and the JSON `Scenes/Main.luqscene` scene format used by the macOS editor. Studio preserves unknown scene object fields when loading and saving.

Vertex edits recalculate normals and are written to project model assets when the scene is saved. Studio supports transform keyframes at 30 FPS: select an object, set a pose and press K to add a key, step frames with comma/period and use Space to preview interpolated animation. Keys are stored in the shared scene file. Studio also supports transform keyframes at 30 FPS: select an object, move it to a pose, press K to add a key, step frames with comma/period and use Space to preview interpolated animation. Keyframes are stored with each object in the shared scene file. The editor remains an early-stage modelling and game-development tool: advanced topology operations beyond face extrusion/inset/bevel and triangle subdivision, UV seam painting and UV unwrapping, sculpting, rigging, skeletal retargeting and node materials, production physics, audio, networking and AAA-scale runtime systems are not yet implemented.

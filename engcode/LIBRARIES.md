# ENGCODE libraries

ENGCODE libraries are grouped by target. A library may be a native library, a browser library, or an ENGCODE module. The compiler currently ships the original console language; the files in this directory establish the public library contracts and examples for the graphics/web implementation. These contracts are not yet wired into the compiler parser.

## Targets

- **Native 2D:** window, drawing, textures, sprites, input, audio, collision, cameras and scenes. Planned backend: SDL2 with OpenGL acceleration.
- **Native 3D:** 3D camera, mesh, material, texture, lighting, model loading, transforms, depth testing and audio. Planned backend: OpenGL through SDL2.
- **Web:** HTML document structure, CSS styling and browser JavaScript modules. Web builds will produce ordinary HTML/CSS/JS assets.
- **ENGCODE modules:** reusable `.eng` source modules.
- **React adapters:** selected React packages only; React is optional and is not required for native or plain-web programs.

## Library naming

`Graphics2D`, `Graphics3D`, `Game`, `Audio`, `UI`, `Web.HTML`, `Web.CSS`, `Web.JavaScript`, and `Web.React`.

## Important status

The compiler does not yet accept `use` statements or compile graphics/web APIs. Do not treat the examples as executable until the corresponding compiler backend is implemented. Existing `say`, `ask`, conditions and repeat blocks remain the supported language syntax.

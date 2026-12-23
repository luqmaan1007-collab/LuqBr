# ENGCODE library ecosystem

ENGCODE separates its language APIs from implementation backends. A library is usable only when its parser/API bindings, target backend, packaging and tests exist. A catalog entry does **not** mean that the library is already integrated.

## ENGCODE-owned APIs

- `Graphics2D`: windows, frame loop, shapes, sprites, textures, cameras, input and 2D collision.
- `Graphics3D`: scenes, transforms, meshes, materials, cameras, lights, depth, model loading and 3D collision.
- `Game`: lifecycle, scenes, entities, input mapping, time step, save data and asset loading.
- `Audio`: playback, mixing, spatial audio and streaming.
- `UI`: game UI, layout, text and accessibility.
- `Web.HTML`, `Web.CSS`, `Web.JavaScript`, `Web.React`: browser-target APIs only.

## Mobile platform SDKs

| SDK | Target | Intended integration |
|---|---|---|
| Android SDK | Android | Kotlin/JNI/NDK, lifecycle, permissions, storage, sensors and APK/AAB packaging |
| Jetpack Compose | Android | Native declarative UI hosting |
| iOS SDK | iOS | Swift/Objective-C interoperability, UIKit lifecycle, permissions and Xcode packaging |
| SwiftUI | iOS | Native declarative UI hosting |
| Metal | iOS, macOS | Apple GPU rendering backend |

These are planned bindings, not currently implemented APIs. Android builds require Android SDK/NDK tooling. iOS builds and signing require macOS and Xcode.

## Candidate native backends and libraries

| Area | Candidate libraries | Intended use |
|---|---|---|
| Windowing/input | SDL3, GLFW | Native windows, keyboard, touch and controllers |
| 2D/3D rendering | raylib, bgfx, OpenGL, Vulkan, Metal | GPU rendering and presentation |
| 2D physics | Box2D | Rigid bodies, contacts and joints |
| 3D physics | Jolt Physics, Bullet | 3D collision and dynamics |
| Audio | miniaudio, OpenAL Soft | Playback, devices and spatial audio |
| Developer UI | Dear ImGui | Debug and editor interfaces |
| Browser graphics | Canvas 2D, WebGL, WebGPU | Web-only rendering backends |

The machine-readable catalog is `cmd/engcode/libraries.json`; inspect it with `engcode libs`.

## Compatibility policy

ENGCODE will not promise compatibility with every library. Native libraries have different licenses, ABIs, platform support, build systems and GPU requirements. Each integration must record its license, supported targets, version, native dependencies and automated tests. Browser-only APIs cannot be linked into native executables, and Apple Metal is not a substitute for Vulkan on iOS.

## Current implementation status

- Console parser and direct interpreter: implemented for the documented core statements.
- C-toolchain executable backend: implemented, but this is a C source backend—not a direct ENGCODE machine-code backend.
- Web export: implemented as a separate browser target using generated HTML/JavaScript.
- Native 2D/3D APIs and native graphics backends: design/catalog stage; not yet wired into executable ENGCODE programs.
- External library catalog entries are candidates, not shipped bindings.

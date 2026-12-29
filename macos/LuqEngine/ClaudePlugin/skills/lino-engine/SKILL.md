---
name: lino-engine
description: Build and modify Lino game engine projects, scenes, procedural models, C++20 and C# scripts, and platform build configurations.
---

# Lino Engine

## Project package

Every project must have a root file named `project.lino`. It is JSON with:

- `format`: `lino-project`
- `version`: integer
- `name`: project display name
- `engine`: `Lino`
- `package.identifier`: stable reverse-DNS identifier
- `package.version`: semantic version
- `package.entryScene`: scene path

Keep project identifiers stable after creation. ZIP imports must contain exactly one valid project root with project.lino.

## Source languages

- C++20: use CMake and source files such as .cpp, .h, and .hpp.
- C#: use .cs files and an SDK-style .csproj; build with dotnet.
- The Lino editor currently edits source text and invokes the installed compiler/toolchain. Do not describe it as a complete IDE or claim integrated debugging, IntelliSense, or a full C# runtime unless implemented.

## Scene authoring

Scene files use JSON with format `luqscene`, version 1, a name, and an objects array. Preserve stable object ids. Current built-in primitive mesh ids are cube, sphere, cylinder, cone, torus, and capsule. Add camera and light nodes explicitly.

## Builds and exports

Inspect the project's manifest and build configuration before running commands. Use CMake for C++ and dotnet for C#. Android APK needs an Android Gradle project and Android SDK/NDK. iOS IPA needs Xcode and Apple signing/provisioning. Windows EXE needs a Windows toolchain or MinGW cross-compiler. macOS DMG packages the macOS editor application.

Use the engine's allowlisted MCP build task when available. Keep output inside the workspace. Report missing toolchains instead of claiming exports succeeded.

## Safety and honesty

The MCP server is scoped to LUQENGINE_WORKSPACE. Do not attempt to read or modify files outside it. Do not run destructive cleanup or shell commands outside the allowlist. Distinguish implemented features from planned systems. Lino is an early-stage engine foundation, not a finished AAA engine.

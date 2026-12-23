# ENGCODE compilation targets and roadmap

## Output types (keep these distinct)

| Output | What it is | Status |
|---|---|---|
| `.eng` direct run | ENGCODE source parsed and interpreted by the Go-hosted runtime | Initial console subset |
| Native desktop executable | Standalone program produced through the current C backend | Implemented bootstrap path; not direct machine-code codegen |
| Native game runtime core | Fixed-step simulation, entities, input/render/audio interfaces | Implemented core; concrete graphics/audio adapters pending |
| Direct machine-code backend | ENGCODE IR to native object code | Not implemented |
| WebAssembly game/runtime backend | ENGCODE IR to WASM and browser host | Not implemented |
| Windows/macOS game packages | Native game executable and app bundles | Not implemented |
| Android APK / iOS IPA | Native mobile game packages | Not implemented |
| OS/kernel backend | Freestanding system objects, linker and boot image | Not implemented |
| Web project | Browser app generated from ENGCODE and run by a browser | Implemented |
| ARM64 runtime distribution | ENGCODE CLI/runtime cross-compiled for ARM64 | CI cross-build target |
| Android app/runtime | Android package with native graphics/input/audio integration | Planned |
| iOS app/runtime | Apple app built and signed with Xcode on macOS | Planned |

## Cross-compiling the ENGCODE runtime

The runtime is written in Go. These commands cross-compile the **ENGCODE tool/runtime**, not a user's `.eng` game into a standalone ARM64 game binary:

```sh
cd engcode
CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -o dist/engcode-linux-arm64 ./cmd/engcode
CGO_ENABLED=0 GOOS=android GOARCH=arm64 go build -o dist/engcode-android-arm64 ./cmd/engcode
```

Android execution/package integration still needs an Android launcher, app packaging, permissions, and native platform libraries. iOS requires Xcode/macOS for final app linking, signing and packaging; a Linux CI runner cannot produce a distributable signed iOS app.

## Native compiler roadmap

1. Stabilize the AST and typed intermediate representation (IR).
2. Add bytecode and a versioned ENGCODE VM.
3. Add a direct ARM64 code generator and ELF object/executable writer; do not route through generated C.
4. Add x86-64 code generation and ABI/runtime support.
5. Add native 2D/3D APIs and a platform abstraction for windowing, GPU, input and audio.
6. Add Android NDK/Vulkan or SDL backend, then iOS Metal/SDL backend built on macOS.
7. Keep web compilation as its own target with browser-specific APIs and tests.

Every target must have executable tests on hardware or a trusted emulator. Cross-compiling the CLI alone does not prove that native games, graphics, audio or mobile apps work.

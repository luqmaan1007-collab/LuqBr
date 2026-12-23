# ENGCODE: unified language and compiler architecture

## Objective

ENGCODE is one general-purpose language. System, AI, frontend, game, and backend
programs are domains and libraries built on the same language core. They are not
separate syntaxes and they must not be implemented by silently translating all
source code into JavaScript.

## Compiler pipeline

`.eng` source -> lexer -> parser -> typed AST -> semantic analysis -> typed,
target-independent IR -> optimization passes -> target backend -> linker/package.

The IR is the contract between the language front end and every backend. A
backend may reject unsupported operations with a precise diagnostic; it must
never silently substitute a different execution model.

## Source language requirements

- Static types, inference where unambiguous, generics, structs, enums, traits,
  modules, functions, closures, error handling, and deterministic diagnostics.
- Explicit ownership and borrowing rules for safe low-level memory access.
- Explicit unsafe blocks for raw pointers, volatile memory, inline assembly,
  and hardware-specific operations.
- A stable ABI and C interoperability for operating-system and library work.
- Async tasks, threads, atomics, channels, and synchronization primitives.
- A package manager with reproducible lockfiles, checksums, and offline builds.

## Execution domains and backend contracts

| Domain | Source-level libraries | Required output/runtime |
|---|---|---|
| System | memory, atomics, interrupts, MMIO, linker sections, boot | freestanding object files, ELF, linker scripts, kernel images |
| Native | standard library, filesystem, process, networking | host machine code and native executables |
| AI | tensors, datasets, model graph, quantization | CPU kernels first; optional GPU/accelerator backends |
| Frontend | UI tree, layout, events, accessibility | browser/WASM and native UI backends |
| Game | window, input, audio, graphics, physics, assets | native runtime and browser/WASM runtime |
| Backend | HTTP, routing, database drivers, serialization | native server binaries and deployable services |

All domains share types, modules, generics, diagnostics, package management, and
the IR. Platform APIs are libraries and compiler intrinsics, not magic syntax.

## Target selection

The intended CLI contract is:

- `engcode check app.eng`: parse and type-check without building.
- `engcode build app.eng --target native`: host executable.
- `engcode build kernel.eng --target system --arch x86_64`: freestanding
  object/image pipeline (requires an appropriate linker/toolchain).
- `engcode build app.eng --target web`: browser/WASM output.
- `engcode build app.eng --target game`: game runtime output.
- `engcode build service.eng --target backend`: native service output.
- `engcode build model.eng --target ai`: model graph and selected compute
  backend output.

These are design goals, not claims that all targets are implemented today.

## Current implementation status

- Existing ENGCODE parser/interpreter: early English-first subset.
- Typed AST semantic-analysis layer now sits between parsed statements and IR
  lowering for the currently supported statement subset. It is not yet a
  complete expression/type system.
- Target-independent IR data structures and verifier are integrated into the
  parser-to-IR pipeline.
- Native game runtime core now provides a deterministic fixed-step world,
  entity lifecycle, finite-vector validation, and platform interfaces for
  input, rendering and audio. No concrete GPU/window/audio platform adapter
  is included yet, so this is not yet a playable graphical game runtime.
- Existing native executable path still emits C and invokes a host C compiler;
  direct machine-code generation and object-file emission remain unimplemented.
- Existing web/game path remains browser project generation with JavaScript/WebGL.
  A WebAssembly backend is not implemented.
- Android APK, iOS IPA, Windows/macOS game packaging, and OS/kernel backends
  remain unimplemented. Cross-building the Go-hosted ENGCODE CLI is not a
  substitute for compiling ENGCODE programs for those targets.

## Implementation sequence

1. **Compiler core:** replace the line-oriented parser with a token lexer and expression AST, add source spans, typed expressions, symbol tables, static type checking, and diagnostics. The current effect-IR lowering is connected but does not yet type-check general expressions.
2. **Native backend:** replace the current IR-to-C bootstrap emitter with a direct object-code backend,
   calling convention, linker integration, debug information, and ABI tests.
3. **Systems profile:** no_std/freestanding standard library, target data
   layouts, pointer types, atomics, volatile MMIO, linker scripts, boot image
   examples, and emulator-based smoke tests.
4. **Language completeness:** variables, expressions, functions with
   parameters and return values, structs, enums, generics, traits, ownership,
   borrowing, and modules.
5. **Runtime libraries:** OS/process/filesystem/networking, concurrency,
   serialization, and stable FFI.
6. **AI stack:** tensor IR, CPU kernels, graph optimizations, model loading,
   quantization, and optional accelerator interfaces.
7. **Frontend and game:** shared UI/event model, WASM/browser backend, native
   window/render/audio/input backends, asset pipeline, and physics libraries.
8. **Backend and ecosystem:** async I/O, HTTP, database adapters, package
   registry, lockfiles, cross-compilation, documentation, and release tooling.

Each stage must add executable examples and CI tests before being marked
implemented. A catalog entry or syntax example alone does not count as a
working feature.

# ENGCODE OS application and game formats

## Source applications: `.eng`

A source application is a UTF-8 ENGCODE source file. The OS app manager will require an explicit manifest before installation. Source apps are validated against the installed ENGCODE language/runtime version and the target's supported APIs.

## Compiled game bundles: `.engb`

The `.engb` suffix is reserved for a versioned binary game bundle. It is not currently a supported compiler output; this document defines the format contract to implement before the extension is treated as stable.

### Container layout (version 1 proposal)

All integer fields are little-endian. The loader must reject unknown major versions, integer overflow, truncated sections, duplicate manifest keys, unsafe asset paths, and payloads exceeding configured resource limits.

| Field | Size | Meaning |
|---|---:|---|
| Magic | 8 bytes | ASCII `ENGAME\0\1` |
| Major version | u16 | Bundle format major |
| Minor version | u16 | Bundle format minor |
| Manifest length | u32 | UTF-8 manifest byte count |
| Program length | u64 | Compiled ENGCODE game payload byte count |
| Asset table length | u32 | Encoded asset index byte count |
| Manifest | variable | Game id, title, runtime ABI, target and permissions |
| Program | variable | Target-compatible compiled game payload |
| Asset table | variable | Relative paths, offsets, lengths, media types and hashes |
| Asset data | variable | Game textures, audio, models, levels and other resources |

The manifest declares minimum ENGCODE runtime ABI, target architecture, required graphics/audio features, memory budget, entry point and requested permissions.

### Security

- Never extract paths containing absolute prefixes, parent traversal, or platform-specific device names.
- Check every offset and length with overflow-safe arithmetic before reading.
- Verify SHA-256 for each asset and the program payload.
- Require package signatures for trusted distribution; hashes alone do not prove publisher identity.
- Run games unprivileged with explicit filesystem and network permissions.
- Apply CPU, memory, storage and frame-time budgets.

### Compatibility

A bundle targets a declared runtime ABI and architecture. ARM64 Linux bundles are not automatically Android or iOS bundles. Android and iOS require their respective native packaging and signing pipelines.

The v1 proposal becomes a stable format only after the reader, writer, fuzz tests, compatibility tests and sample game packages are implemented.

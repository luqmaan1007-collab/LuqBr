# Lino for Windows

**Release package:** `Lino.exe`  
**Platform:** Windows x64  
**Version:** [Add version]

## About

Lino is a game-engine development application. The Windows release packages the
Lino Studio and game-player components inside one downloadable executable.

## Installation and first launch

1. Download `Lino.exe` from the GitHub Release assets.
2. Run `Lino.exe`.
3. On first launch, Lino extracts its embedded components into the user's
   Local AppData folder and starts Lino Studio.

Keep the downloaded `Lino.exe` available. The extracted components are used by
the launcher when starting the application.

## Important

This is a Windows x64 build. Windows SmartScreen may display a warning if the
executable is not signed with a trusted code-signing certificate.

## Release notes

- One downloadable Windows file: `Lino.exe`.
- Lino Studio and the player executable are embedded in the launcher.
- The GitHub Actions workflow builds and tests the runtime before packaging.

## Support

Report issues in the LuqBr repository and include your Windows version and the
relevant build log.

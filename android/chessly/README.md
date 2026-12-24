# Chessly AI (Android)

Android Studio project for a Stockfish-powered chess companion.

## Features
- Embedded chess board and local-vs-engine play.
- Stockfish WASM loaded from the official `@lichess-org/stockfish-web` CDN package via jsDelivr (network required).
- Side-to-move and player-colour are separate, explicit state; engine only moves when the selected player is not to move.
- Start/stop autoplay, move suggestions, strength/depth controls.
- Optional Android floating panel. Overlay permission is requested explicitly; Accessibility service is user-enabled in Android Settings.
- External-app automation is gated to an explicitly configured owned/authorized package and requires a calibrated board + supplied FEN. No stealth capture or global tap injection.

## Build
Open this folder in Android Studio (Giraffe or newer), allow Gradle sync, then run on Android 8+. Overlay mode requires the user to grant “Display over other apps” and enable Chessly AI Accessibility in Settings.

## External Chessly integration
Set `chessly_target_package` in `res/values/strings.xml` to your own Chessly Android package id. The companion does not guess board state from arbitrary apps. For reliable integration, have Chessly expose its current FEN and whose turn it is through an explicit deep link/broadcast/API, then pass that state to the companion. External autoplay is intentionally disabled until the target app integration is configured and confirmed.

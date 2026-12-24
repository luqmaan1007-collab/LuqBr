# Chessly AI (Android)

Android Studio project for a Stockfish-powered chess companion.

## Features
- Embedded chess board and local-vs-engine play.
- Stockfish WASM loaded from the Lichess Stockfish web package via jsDelivr (network required).
- Side-to-move and player-colour are separate, explicit state; engine only moves when the selected player is not to move.
- Start/stop autoplay, move suggestions, strength/depth controls.
- Optional Android floating panel. Overlay permission is requested explicitly; Accessibility service is user-enabled in Android Settings.
- Generic 8x8 board geometry: `BoardCalibration` maps all 64 algebraic squares to screen coordinates for any standard square board, independent of board colors or piece artwork. It supports White-at-bottom and flipped orientation.
- Accessibility gesture bridge can perform a UCI move as source-square and destination-square taps, but only while the configured target package is foregrounded.

## Cross-app board support: current scope
The 64-square coordinate mapper and authorized tap bridge are implemented. They are the interaction layer, not a universal vision system. The app does **not yet** automatically find board edges, recognize pieces, infer FEN/side-to-move, or calibrate arbitrary screen layouts. A board must first be calibrated and its position supplied by an explicit integration before `performMove` is called. Therefore, do not treat "all boards" as automatic recognition or guaranteed compatibility.

The configured target package id is `com.chess`. Change `res/values/strings.xml` only to an app you own or are authorized to control. Accessibility taps are blocked unless that exact package is the foreground app. The service does not read other apps' screen contents. The floating overlay permission alone does not grant tap access.

## Build
Open this folder in Android Studio (Giraffe or newer), allow Gradle sync, then run on Android 8+. Overlay mode requires the user to grant "Display over other apps". Screen taps additionally require the user to enable Chessly AI Accessibility in Android Settings.

## Next integration step
Connect Chessly's own board state (FEN, side to move, and board bounds) to the companion, construct a `BoardCalibration`, validate the engine's UCI move against that FEN, then call `ChessAccessibilityService.instance?.performMove(calibration, uci)`. For other apps, only integrate with explicit user authorization and a position feed. Automatic visual recognition remains future work.

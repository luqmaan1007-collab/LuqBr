# Chessly AI (Android)

Android Studio project for a Stockfish-powered chess companion.

## Features
- Embedded chess board and local-vs-engine play.
- Stockfish WASM loaded from the Lichess Stockfish web package via jsDelivr (network required).
- Side-to-move and player-colour are separate, explicit state; engine only moves when the selected player is not to move.
- Start/stop autoplay, move suggestions, strength/depth controls.
- Optional Android floating panel. Overlay permission is requested explicitly; Accessibility service is user-enabled in Android Settings.
- Generic 8x8 board geometry: `BoardCalibration` maps all 64 algebraic squares to screen coordinates for any standard square board, independent of board colors or piece artwork. It supports White-at-bottom and flipped orientation.
- Screenshot analysis MVP: `BoardVision.detect(bitmap)` searches a supplied screenshot for a square 8x8 checker pattern and returns a candidate board rectangle plus heuristic occupied-square hints.
- FEN/piece pipeline: `ChessFenRecognizer` accepts labeled screenshot samples for all 12 piece codes, classifies matching occupied squares, reports uncertain squares instead of forcing guesses, and encodes a square-to-piece map as standard six-field FEN.
- Accessibility gesture bridge can perform a UCI move as source-square and destination-square taps, but only while the configured target package is foregrounded.

## Cross-app board support: current scope
The 64-square coordinate mapper, authorized tap bridge, and an initial bitmap-based board-locator are implemented. `BoardVision` can analyze a screenshot bitmap supplied by a caller and estimate an axis-aligned 8x8 board using checker-square color patterns. It is not yet wired to Android screen capture, so the app does not automatically obtain screenshots from other apps. To use the new classifier, an integration must provide a screenshot and calibration, then label one visible example for each piece code (`P N B R Q K p n b r q k`) using `ChessFenRecognizer.train(bitmap, calibration, square, code)`. `recognize` returns classified squares and an explicit unknown-square set; `toFen` encodes a reviewed square map and requires exactly one king per side. The classifier is example/template-based, not a pretrained neural model: it is intended for a stable board theme and is not dependable across arbitrary artwork or layouts. Side-to-move, castling rights, en-passant square, and move counters must be supplied from game state or confirmed by the user; they cannot be inferred reliably from a still image. Do not send an unreviewed prediction to Stockfish or automate a move while any square is unknown. Therefore, do not treat this as universal automatic recognition or guaranteed compatibility.

The configured target package id is `com.chess`. Change `res/values/strings.xml` only to an app you own or are authorized to control. Accessibility taps are blocked unless that exact package is the foreground app. The service does not read other apps' screen contents. The floating overlay permission alone does not grant tap access.

## Build
Open this folder in Android Studio (Giraffe or newer), allow Gradle sync, then run on Android 8+. Overlay mode requires the user to grant "Display over other apps". Screen taps additionally require the user to enable Chessly AI Accessibility in Android Settings.

## Next integration step
Connect Chessly's own board state (FEN, side to move, and board bounds) to the companion, construct a `BoardCalibration`, validate the engine's UCI move against that FEN, then call `ChessAccessibilityService.instance?.performMove(calibration, uci)`. For other apps, only integrate with explicit user authorization and a position feed. Automatic visual recognition remains future work.

# Gameplay systems added

## Generated world
The world database creates 300 fictional clubs by default, with 23 generated players each. Names, nationalities, positions, player attributes and club ratings are generated from a repeatable seed. The generator is a Blueprint-callable C++ function. These are fictional placeholder data, not licensed clubs or players.

## Player career
The career save structure tracks appearances, goals, assists, clean sheets, training XP, overall rating, estimated transfer value, season and trophies. Match and training methods update the career record. The game still needs menu screens, season simulation, contract/transfer logic and match-result integration to become a complete career mode.

## Controls
The player class now exposes sprint, touch movement, pass, dribble, tackle, and begin/release charged shot calls. A UMG touch HUD or Enhanced Input mapping must call these methods. Charged shooting scales shot force based on hold duration. Dribbling is a basic server-side ball nudge prototype, not an animation-driven possession system.

## Goal net physics
AFootballGoalNet creates a constrained lattice of simulated physics nodes with a fixed perimeter and spring-like links. It is a prototype physics net; visual rope/mesh rendering, high-speed stability tuning, collision testing, replication optimization and authored goal attachment still need integration and device testing.

## Console platform
PlayStation 5 is not a generally available Unreal target. Build support is gated on licensed Sony SDK/platform integration and a developer-authorized runner. See PS5_SUPPORT.md.

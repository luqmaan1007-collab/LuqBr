# LuqFootball Mac

A separate macOS-focused Godot 4.8 football game prototype. This folder does not replace the Android project.

## Current build
- Lightweight Godot 4.8 project using the Compatibility renderer.
- Procedural 3D footballer rigs with a shaped torso, shorts, sleeves, articulated arms and legs, face details, hair, boots, socks and shirt numbers.
- Procedural run cycle for arms, thighs and lower legs.
- Ball physics, offline exhibition match, scoreboard, match clock and follow camera.
- No large external model or texture packs; geometry is generated at runtime to keep the project compact.

## Controls
- WASD: move
- Shift: sprint
- Space: shoot
- F: pass

## Open locally
Open this folder's project.godot in Godot 4.8 and press F5.

## Build
The GitHub Actions workflow at .github/workflows/luqfootball-mac.yml exports the Apple Silicon macOS app, packages a DMG and uploads both as workflow artifacts. It runs on pushes to feat/luqfootball-mac-realistic and manual dispatch.

## Current limitations
The character meshes are detailed procedural placeholders, not photogrammetry or licensed professional player scans. Animation is a procedural locomotion cycle, not motion capture. Team AI, tactics, career modes, multiplayer, licensed teams and a full 300-team database are not included in this prototype yet. A final DMG is produced by CI only after the macOS export job succeeds.

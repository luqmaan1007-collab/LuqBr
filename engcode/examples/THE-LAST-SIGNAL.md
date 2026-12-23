# THE LAST SIGNAL — ENGCODE game

The playable project source is `the-last-signal.eng`. It is written in ENGCODE's existing first-person horror scene language; it is not a Luau project and does not translate the game source to Luau.

## Build

From the repository root:

```sh
cd engcode
go build -o dist/engcode ./cmd/engcode
./dist/engcode check examples/the-last-signal.eng
./dist/engcode web build examples/the-last-signal.eng -o dist/the-last-signal
cd dist/the-last-signal
npm install
npm run dev
```

The ENGCODE compiler builds the browser game from the ENGCODE source. The compiler workflow also production-builds it and uploads the result as the `the-last-signal-game-site` Actions artifact.

## Current playable slice

- First-person 3D exploration with keyboard/mouse and mobile touch controls from the existing horror runtime.
- Forest, service road, abandoned cabin, research station, watchtower, radio mast and underground-sector entrance geometry.
- Six collectible signal components and an exit objective.
- Four-player room configuration using the runtime's current peer-to-peer room support.
- Existing atmospheric lighting, fog, flashlight, ambient encounter/scare event and creature-model loading.

## Not implemented yet

The source language/runtime currently does not implement hunger/thirst/temperature/fatigue simulation, inventory and crafting, placeable base-building, fireplace fuel, water purification, vehicle physics, save persistence, quest state, dedicated monster AI/pathfinding, server-authoritative Roblox networking, or Roblox Marketplace purchases. Those features must be added to the ENGCODE game grammar/runtime before they can be authored as working ENGCODE game systems. The current multiplayer room is browser peer-to-peer and is not server-authoritative.

The creature models currently reuse placeholder ghost/skeleton assets; they are not final photorealistic custom monsters. The current wall declarations provide blockout geometry rather than a finished photorealistic environment.

The game is a first playable ENGCODE scene milestone, not yet the complete feature list in the design brief.

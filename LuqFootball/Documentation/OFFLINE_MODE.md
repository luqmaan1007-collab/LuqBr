# Offline single-player

LuqFootball's match foundation is designed to launch locally as an Unreal standalone game. The existing game mode creates the pitch, ball, local player start and an AI opponent without contacting a backend. This is the offline single-player path; online multiplayer features are not included in this path.

## Local persistence
- Career profile is saved to the device using Unreal SaveGame slots.
- Squad and formation data are saved separately on the device.
- Career progress can store match appearances, goals, assists, clean sheets, training XP, rating, estimated value and trophy records.
- The fictional 300-team database is generated locally from a seed and does not require a web service.

## Blueprint integration
Get the Game Instance Subsystem of type UFootballOfflineProfile. Use LoadCareer/LoadSquad when entering the career or team screens; call SaveCareer/SaveSquad after changes. CreateNewCareer creates and saves a local profile. Check GetOfflineStatus for a display-ready status string.

## Offline limitations
- No online matchmaking, cloud saves, cross-device sync, live updates, remote account login, friends, online leaderboards or online purchases while disconnected.
- Local save files remain on the device and may be lost if the app is uninstalled or its data is cleared. Cloud backup is a separate online feature.
- The project still needs UI screens to expose career creation, save/load, squad editing and offline mode selection.

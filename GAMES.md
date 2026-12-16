# LuqBr game streaming status

LuqBr currently provides a Linux desktop session, VNC/noVNC as the primary remote desktop path, and optional WebRTC video transport. The mobile UI includes touch profiles for Roblox, Fortnite, and Counter-Strike 2 (CS2).

## Important distinction

A control profile is not the game itself. Selecting a game changes the on-screen joystick/buttons and sends input to the remote desktop. The game must still be installed, launchable, and compatible with the host.

GitHub-hosted Ubuntu Actions runners provide ordinary virtualized CPU resources, not a guaranteed dedicated gaming GPU. A virtual X display and VNC make the desktop accessible; they do not create GPU acceleration. This workflow is therefore a browser/desktop streaming prototype, not a certified cloud gaming host.

## Game compatibility

| Game | Linux/host status | Current LuqBr support |
|---|---|---|
| Roblox | Linux support is unofficial and depends on a compatible community runtime such as Sober; Roblox updates can break it. | Touch profile included. Launcher starts only if `sober` is already installed. Not tested on Actions. |
| Fortnite | Fortnite's anti-cheat/platform requirements prevent claiming that it runs on this standard Linux Actions image. | Touch profile included for a future supported host. Launcher deliberately reports unsupported rather than pretending it launched. |
| CS2 | Has a native Linux version, but needs Steam, installed game files, compatible graphics drivers, and usable GPU/Vulkan acceleration. | Touch profile included. Launcher starts Steam only if installed. Not tested on Actions. |

## To run a session

1. Add a repository Actions secret named `LUQBR_ACCESS_PASSWORD` with at least 16 characters.
2. Open **Actions → LuqBr Cloud Desktop Session → Run workflow**.
3. Choose a session duration (up to 360 minutes).
4. Copy the runtime URL and VNC URL from the workflow log.
5. Open the runtime URL on your phone or iPad. Enter both URLs and the secret value.
6. VNC asks for the first 8 characters of that same secret. Select a game profile to show its mobile controls.

For genuinely playable native games, use a compatible GPU-equipped host (or a supported GPU runner) and install the relevant game and launcher there. Do not treat a longer Actions session as a substitute for GPU hardware. Anti-cheat restrictions cannot be solved simply by switching Ubuntu versions.

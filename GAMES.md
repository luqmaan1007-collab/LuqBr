# LuqBr game launchers

The mobile menu includes Roblox, Counter-Strike 2 (CS2), and Chess.com. Fortnite is intentionally not included.

## Launch behavior

| App | What LuqBr does | Requirements / limitations |
|---|---|---|
| Roblox | The workflow attempts to install the community Sober Flatpak runtime; Launch starts Sober. | Sober is unofficial. It may not run on GitHub Actions because the runner has no guaranteed gaming GPU or Android-compatible graphics stack. First launch may require setup and Roblox sign-in. |
| Counter-Strike 2 | The workflow attempts to install the Steam client; Launch opens Steam's CS2 install page (App ID 730). | You must sign in to your Steam account and complete the game installation. Actions runners do not provide a guaranteed gaming GPU/Vulkan acceleration, so playable performance is not guaranteed. |
| Chess.com | Opens https://www.chess.com in the remote Chromium browser. | Requires an internet connection; sign in on Chess.com if desired. |

## Streaming and controls

- noVNC/VNC remains the primary stream. The workflow uses a 1280×720 virtual desktop and Tight encoding tuned for lower bandwidth.
- The mobile game-control overlay is above the VNC iframe so its joystick and buttons can receive touch input.
- Controls send keyboard/mouse events to the remote X desktop. Some games may still require their own in-game keybind configuration.

## Start a session

1. Add the repository Actions secret `LUQBR_ACCESS_PASSWORD` with at least 16 characters.
2. Open **Actions → LuqBr Cloud Desktop Session → Run workflow**.
3. Copy the new Runtime URL and VNC URL from **Publish temporary session endpoints**.
4. Open the Runtime URL on your phone and enter both URLs and the session password.
5. The VNC password is the first 8 characters of the session password.

GitHub Actions is a temporary prototype host, not a dedicated cloud gaming machine. For reliable CS2/Roblox gameplay, use a compatible GPU-equipped host.

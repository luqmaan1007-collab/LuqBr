# LuqBr app launchers

The mobile menu includes Roblox and Chess.com. Fortnite is intentionally not included.

## Launch behavior

| App | What LuqBr does | Requirements / limitations |
|---|---|---|
| Roblox | The workflow attempts to install the community Sober Flatpak runtime; Launch starts Sober. | Sober is an Android-based Roblox compatibility app, not an OS or full Android emulator. Graphics acceleration is not guaranteed. Sign in with your own Roblox account. |
| Google Chrome | Launches the separately installed Google Chrome desktop app. | Installed in the workflow; GPU acceleration is not guaranteed. |\n| Chess.com | Opens https://www.chess.com in the remote Chromium browser. | Requires an internet connection; sign in on Chess.com if desired. |

## Streaming and controls

- noVNC/VNC remains the primary stream. The workflow uses a 1280×720 virtual desktop and Tight/ZRLE encoding tuned for lower bandwidth.
- The mobile game-control overlay is above the VNC iframe so its joystick and buttons can receive touch input.
- Controls send keyboard/mouse events to the remote X desktop. Some games may still require their own in-game keybind configuration.

## Start a session

1. Add the repository Actions secret `LUQBR_ACCESS_PASSWORD` with at least 16 characters.
2. Open **Actions → LuqBr Cloud Desktop Session → Run workflow**.
3. Copy the new Runtime URL and VNC URL from **Publish temporary session endpoints**.
4. Open the Runtime URL on your phone and enter both URLs and the session password.
5. The VNC password is the first 8 characters of the session password.

GitHub Actions is a temporary prototype host, not a dedicated cloud gaming machine. Roblox performance is not guaranteed on this host.


## Accounts and saved progress

LuqBr does not create third-party accounts or store game passwords. Create/sign in to Roblox, Steam, and Chess.com directly with their official services. Progress is retained by those services when cloud saving is supported and enabled. GitHub Actions runners are temporary, so local Sober/Steam/browser data may reset between runs.

The Settings & accounts panel contains official account links and a VNC quality preference. Google Chrome is installed alongside embedded Chromium. Sober remains a desktop app inside the Linux session; this workflow does not boot Android as its operating system.

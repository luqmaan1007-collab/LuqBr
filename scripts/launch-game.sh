#!/usr/bin/env bash
set -euo pipefail
GAME="${1:-}"
case "$GAME" in
  cs2)
    if ! command -v steam >/dev/null 2>&1; then
      echo "Steam client is not installed on this runner. The workflow attempts to install Steam; if it is still unavailable, use a GPU-equipped Linux host with Steam."
      exit 2
    fi
    echo "Opening Counter-Strike 2 in Steam. Sign in to Steam and install CS2 in the Steam client if it is not already installed."
    nohup steam steam://install/730 >/tmp/luqbr-cs2.log 2>&1 </dev/null &
    ;;
  roblox)
    if command -v flatpak >/dev/null 2>&1 && flatpak list --app 2>/dev/null | grep -q 'org.vinegarhq.Sober'; then
      echo "Launching Roblox through Sober. First launch may require setup and a Roblox sign-in."
      nohup flatpak run org.vinegarhq.Sober >/tmp/luqbr-roblox.log 2>&1 </dev/null &
    elif command -v sober >/dev/null 2>&1; then
      nohup sober >/tmp/luqbr-roblox.log 2>&1 </dev/null &
    else
      echo "Sober (the community Roblox Linux runtime) is not installed. This Actions runner may not support its graphics requirements."
      exit 2
    fi
    ;;
  chess)
    echo "Chess.com is opened in the LuqBr browser."
    ;;
  *)
    echo "Usage: $0 {roblox|cs2|chess}"
    exit 2
    ;;
esac

#!/usr/bin/env bash
set -euo pipefail
GAME="${1:-}"
case "$GAME" in
  chrome)
    if command -v google-chrome >/dev/null 2>&1; then
      echo "Launching Google Chrome in the remote desktop."
      nohup google-chrome --no-sandbox --disable-dev-shm-usage --new-window https://www.google.com >/tmp/luqbr-chrome.log 2>&1 </dev/null &
    else
      echo "Google Chrome is not installed. Check the Chrome install step in Actions."
      exit 2
    fi
    ;;
  roblox)
    if command -v flatpak >/dev/null 2>&1 && flatpak list --app 2>/dev/null | grep -q 'org.vinegarhq.Sober'; then
      echo "Launching Roblox through Sober. Complete first-run setup and sign in if prompted."
      nohup flatpak run org.vinegarhq.Sober >/tmp/luqbr-roblox.log 2>&1 </dev/null &
    elif command -v sober >/dev/null 2>&1; then
      nohup sober >/tmp/luqbr-roblox.log 2>&1 </dev/null &
    else
      echo "Roblox runtime Sober is not installed. Check the Flatpak install step in Actions."
      exit 2
    fi
    ;;
  cs2)
    if command -v flatpak >/dev/null 2>&1 && flatpak list --app 2>/dev/null | grep -q 'com.valvesoftware.Steam'; then
      echo "Opening Steam. Sign in, then install Counter-Strike 2 from your Library. This runner has no guaranteed gaming GPU."
      nohup flatpak run com.valvesoftware.Steam -applaunch 730 >/tmp/luqbr-steam.log 2>&1 </dev/null &
    elif command -v steam >/dev/null 2>&1; then
      echo "Opening Steam. Sign in, then install Counter-Strike 2 from your Library."
      nohup steam -applaunch 730 >/tmp/luqbr-steam.log 2>&1 </dev/null &
    else
      echo "Steam is not installed. Check the Steam Flatpak install step in Actions."
      exit 2
    fi
    ;;
  *)
    echo "Usage: $0 {roblox|cs2}"
    exit 2
    ;;
esac

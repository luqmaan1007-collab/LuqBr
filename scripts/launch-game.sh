#!/usr/bin/env bash
set -euo pipefail
GAME="${1:-}"
case "$GAME" in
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
  *)
    echo "Usage: $0 {roblox}"
    exit 2
    ;;
esac

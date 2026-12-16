#!/usr/bin/env bash
set -euo pipefail
GAME="${1:-}"
case "$GAME" in
  cs2)
    if command -v steam >/dev/null 2>&1; then
      echo "Steam is installed. CS2 still requires a valid Steam installation, game files and working GPU/Vulkan acceleration."
      nohup steam steam://rungameid/730 >/tmp/luqbr-cs2.log 2>&1 </dev/null &
    else
      echo "CS2 is not installed. This runner does not provide a guaranteed gaming GPU; install and validate on a GPU-equipped Linux host."
      exit 2
    fi
    ;;
  roblox)
    if command -v sober >/dev/null 2>&1; then
      nohup sober >/tmp/luqbr-roblox.log 2>&1 </dev/null &
    else
      echo "Roblox is not installed. Linux compatibility depends on a supported Roblox runtime such as Sober and may change."
      exit 2
    fi
    ;;
  fortnite)
    echo "Fortnite is not supported by this Linux Actions image. Anti-cheat and platform restrictions prevent claiming it will launch here."
    exit 2
    ;;
  *)
    echo "Usage: $0 {roblox|fortnite|cs2}"
    exit 2
    ;;
esac

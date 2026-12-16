#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-linux}"
export DISPLAY="${DISPLAY:-:99}"
case "$MODE" in
  linux)
    pkill -x plank 2>/dev/null || true
    if command -v xfconf-query >/dev/null 2>&1; then
      xfconf-query -c xsettings -p /Net/ThemeName -s "Adwaita-dark" 2>/dev/null || true
      xfconf-query -c xsettings -p /Net/IconThemeName -s "Adwaita" 2>/dev/null || true
    fi
    echo "Linux XFCE desktop selected."
    ;;
  windows)
    if ! command -v wine >/dev/null 2>&1; then
      echo "Wine is not installed on this runner. Linux desktop remains active."
      exit 2
    fi
    export WINEPREFIX="$HOME/.local/share/luqbr-wine"
    mkdir -p "$WINEPREFIX"
    if [ ! -f "$WINEPREFIX/system.reg" ]; then
      timeout 120s wineboot --init || true
    fi
    nohup wine explorer /desktop=LuqBr-Windows,1280x720 explorer.exe >/tmp/luqbr-windows.log 2>&1 </dev/null &
    echo "Started a Windows-compatible Wine desktop window. This is not a licensed Windows virtual machine."
    ;;
  macos)
    if command -v xfconf-query >/dev/null 2>&1; then
      xfconf-query -c xsettings -p /Net/ThemeName -s "Arc-Dark" 2>/dev/null || true
      xfconf-query -c xsettings -p /Net/IconThemeName -s "Papirus" 2>/dev/null || true
      xfconf-query -c xsettings -p /Gtk/FontName -s "Cantarell 10" 2>/dev/null || true
    fi
    if command -v plank >/dev/null 2>&1; then
      pkill -x plank 2>/dev/null || true
      nohup plank >/tmp/luqbr-dock.log 2>&1 </dev/null &
    fi
    echo "Applied a macOS-inspired Linux theme and dock. This is not Apple macOS."
    ;;
  *)
    echo "Usage: $0 {linux|windows|macos}" >&2
    exit 2
    ;;
esac

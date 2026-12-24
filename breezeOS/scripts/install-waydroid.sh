#!/bin/sh
set -eu
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo: sudo $0"; exit 1; }
. /etc/os-release
case "${ID:-}" in debian|ubuntu) ;; *) echo "Waydroid setup expects Debian/Ubuntu."; exit 1;; esac
apt-get update
apt-get install -y ca-certificates curl
curl --proto '=https' --tlsv1.2 -fsSL https://repo.waydro.id | bash
apt-get update
apt-get install -y waydroid
systemctl enable --now waydroid-container
if [ ! -e /dev/binder ] && [ ! -e /dev/anbox-binder ] && [ ! -d /dev/binderfs ]; then
  echo "WARNING: binder/binderfs not detected. Check host kernel support before starting Android."
fi
echo "Installed. Run as your normal desktop user: waydroid init"
echo "Then log into breezeOS Wayland and run: waydroid session start && waydroid show-full-ui"

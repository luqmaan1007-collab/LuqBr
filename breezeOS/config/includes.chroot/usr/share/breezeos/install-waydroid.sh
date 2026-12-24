#!/bin/sh
set -eu
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo."; exit 1; }
apt-get update
apt-get install -y ca-certificates curl
curl --proto '=https' --tlsv1.2 -fsSL https://repo.waydro.id | bash
apt-get update
apt-get install -y waydroid
systemctl enable --now waydroid-container
if [ ! -e /dev/binder ] && [ ! -e /dev/anbox-binder ] && [ ! -d /dev/binderfs ]; then
  echo "WARNING: binder/binderfs not detected; check host kernel support."
fi
echo "Now run as your desktop user: waydroid init"

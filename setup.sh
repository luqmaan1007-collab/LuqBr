#!/usr/bin/env bash
set -Eeuo pipefail

# LuqBr setup helper.
# This prepares a local checkout for editing. Chromium itself is installed
# and verified by GitHub Actions on its Linux runner, not on this Android phone.

REPO="https://github.com/luqmaan1007-collab/LuqBr.git"
DIR="${1:-$HOME/LuqBr}"

if ! command -v git >/dev/null 2>&1; then
  echo "Git is required. Install it with: pkg install git"
  exit 1
fi

if [ -d "$DIR/.git" ]; then
  git -C "$DIR" pull --ff-only
else
  git clone "$REPO" "$DIR"
fi

echo
echo "LuqBr repository ready at: $DIR"
echo "Remote Chromium verification is configured in:"
echo "  $DIR/.github/workflows/chromium.yml"
echo
echo "To run it: open the repository on GitHub, choose Actions,"
echo "select 'LuqBr Chromium Runner', then choose Run workflow."
echo
echo "Important: GitHub Actions runners are temporary CI machines."
echo "This setup verifies Chromium and uploads a screenshot artifact;"
echo "it does NOT provide an always-on browser server or a live browser"
echo "connection to http://127.0.0.1:8080."

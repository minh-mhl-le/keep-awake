#!/bin/zsh
set -euo pipefail
ROOT_DIR=${0:A:h:h}
if [[ $EUID -eq 0 ]]; then
  print -u2 'Run this installer as the account that will use the app.'
  exit 1
fi
"$ROOT_DIR/scripts/build-app.sh"
print 'Administrator authentication installs the app and its sleep-setting helper.'
sudo "$ROOT_DIR/scripts/install-root.sh" "$(id -u)" "$ROOT_DIR/dist"
open '/Applications/Keep Awake.app'

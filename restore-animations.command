#!/bin/zsh
set -eu
adb="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
if [[ "$("$adb" -d shell getprop ro.product.model)" != SM-X115 ]]; then
  echo "Connect one Galaxy Tab A9 (SM-X115) via USB and authorise debugging."
  exit 1
fi
"$adb" -d shell 'for k in window_animation_scale transition_animation_scale animator_duration_scale; do settings put global "$k" 1; echo "$k $(settings get global "$k")"; done'

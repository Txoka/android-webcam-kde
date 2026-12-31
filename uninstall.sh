#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID != 0 ]] || exit 1
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "const removeWidget = true; $(cat panel.js)"
systemctl --user stop android-webcam.service || true
rm -f "$HOME/.config/systemd/user/android-webcam.service" \
      "$HOME/.local/lib/android-webcam-kde/webcam.py" "$HOME/.config/android-webcam-kde.json"
rm -rf -- "$HOME/.local/share/plasma/plasmoids/io.github.txoka.androidwebcam"
systemctl --user daemon-reload
if [[ ${1:-} != --user-only ]]; then
    pkexec /usr/bin/bash "$PWD/driver.sh" remove
fi

#!/bin/bash
set -euo pipefail
cd /usr/lib/android-webcam-kde
[[ $EUID != 0 ]] || { echo "Run as your Plasma user." >&2; exit 1; }
case ${1:-} in
    --remove) remove=true ;;
    '') remove=false ;;
    *) echo "Usage: android-webcam-setup [--remove]" >&2; exit 2 ;;
esac
if $remove; then
    systemctl --user stop android-webcam.service
    pkexec /usr/bin/bash "$PWD/driver.sh" remove
else
    pkexec /usr/bin/bash "$PWD/driver.sh" install
fi
systemctl --user daemon-reload
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "const removeWidget = $remove; $(cat panel.js)"

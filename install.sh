#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID != 0 ]] || { echo "Run the installer as your Plasma user." >&2; exit 1; }
for cmd in adb scrcpy v4l2-ctl notify-send qdbus6 python3 make g++ pkg-config; do
    command -v "$cmd" >/dev/null || { echo "Missing $cmd" >&2; exit 1; }
done
make
if [[ ${1:-} != --user-only ]]; then
    pkexec /usr/bin/bash "$PWD/driver.sh" install
fi
dest="$HOME/.local/share/plasma/plasmoids/io.github.txoka.androidwebcam"
install -Dm644 webcam.py "$HOME/.local/lib/android-webcam-kde/webcam.py"
install -Dm644 android-webcam.service "$HOME/.config/systemd/user/android-webcam.service"
systemctl --user daemon-reload
mkdir -p "$dest"
cp -R widget/. "$dest/"
install -m755 build/libwebcam.so "$dest/contents/ui/backend/libwebcam.so"
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "const removeWidget = false; $(cat panel.js)"

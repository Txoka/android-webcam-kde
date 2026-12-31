#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
make
mkdir -p build/backend
cp widget/contents/ui/backend/qmldir build/libwebcam.so build/backend/
cp tests/waiting.qml build/
[[ $(systemctl --user is-active android-webcam.service) == active ]] || {
    echo 'Start once with no phone connected to enter the waiting state.' >&2
    exit 1
}
# Isolate settings so a regression cannot overwrite the user's saved serial.
temporary=$(mktemp -d)
trap 'rm -rf -- "$temporary"' EXIT
mkdir "$temporary/.config"
HOME="$temporary" QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen \
    timeout 8 /usr/lib/qt6/bin/qml build/waiting.qml
[[ ! -e $temporary/.config/android-webcam-kde.json ]]
[[ $(systemctl --user is-active android-webcam.service) == inactive ]]

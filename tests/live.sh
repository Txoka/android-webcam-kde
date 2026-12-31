#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
make
mkdir -p build/backend
cp widget/contents/ui/backend/qmldir build/libwebcam.so build/backend/
cp tests/live.qml tests/settings.qml widget/contents/ui/Settings.qml build/
case $(systemctl --user is-active android-webcam.service) in
    inactive|failed) ;;
    *) echo "Stop the camera before running this test." >&2; exit 1 ;;
esac
config="$HOME/.config/android-webcam-kde.json"
backup=$(mktemp -d)
cleanup() {
    systemctl --user stop android-webcam.service
    if [[ -f $backup/settings ]]; then
        mv "$backup/settings" "$config"
    else
        rm -f "$config"
    fi
    rmdir "$backup"
    cat build/live.log
}
if [[ -f $config ]]; then cp -p "$config" "$backup/settings"; fi
trap cleanup EXIT
QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen timeout 25 /usr/lib/qt6/bin/qml build/settings.qml
QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="qml.debug=true;qml.warning=true" QT_QPA_PLATFORM=offscreen timeout 28 /usr/lib/qt6/bin/qml build/live.qml >build/live.log 2>&1 &
pid=$!
frames=0
for i in {1..100}; do
    if systemctl --user is-active --quiet android-webcam.service; then
        timeout 4 v4l2-ctl -d10 --get-fmt-video --stream-mmap --stream-count=30 --stream-to=/dev/null
        frames=30
        break
    fi
    sleep .2
done
wait "$pid"
[[ $frames == 30 ]]
grep -q PASS build/live.log

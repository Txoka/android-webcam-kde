#!/bin/bash
set -euo pipefail
export PATH=/usr/bin
modules=/etc/modules-load.d/android-webcam-kde.conf
options=/etc/modprobe.d/android-webcam-kde.conf
settings='options v4l2loopback devices=1 video_nr=10 card_label="Android Webcam" exclusive_caps=1'
name=/sys/class/video4linux/video10/name
check_owned() {
    if [[ -L $1 || -e $1 ]] && ! { [[ -f $1 && ! -L $1 ]] && printf '%s\n' "$2" | cmp -s - "$1"; }; then
        echo "Refusing to overwrite modified file $1" >&2
        exit 1
    fi
}
check_owned "$modules" v4l2loopback
check_owned "$options" "$settings"
case ${1:-} in
install)
    if [[ -d /sys/module/v4l2loopback ]]; then
        [[ -r $name && $(<"$name") == 'Android Webcam' && $(</sys/module/v4l2loopback/parameters/exclusive_caps) == Y* ]] ||
            { echo 'Existing loopback configuration conflicts. Check loaded devices.' >&2; exit 1; }
    elif [[ -e /dev/video10 ]]; then
        echo 'Video10 is occupied.' >&2
        exit 1
    fi
    if modprobe -c | grep -E '^options v4l2loopback ' | grep -Fvx "$settings"; then
        echo 'Resolve conflicting module options first.' >&2
        exit 1
    fi
    printf '%s\n' "$settings" | install -Dm644 /dev/stdin "$options"
    echo v4l2loopback | install -Dm644 /dev/stdin "$modules"
    modprobe v4l2loopback
    udevadm settle
    [[ $(<"$name") == 'Android Webcam' ]]
    ;;
remove)
    rm -f -- "$modules" "$options"
    echo 'Driver configuration removed. Reboot to unload the module.'
    ;;
*) exit 2 ;;
esac

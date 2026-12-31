#!/usr/bin/python3
"""Supervise one scrcpy producer. systemd owns the entire process group."""
import fcntl
import json
import os
from pathlib import Path
import re
import signal
import socket
import struct
import subprocess as sp
import sys
import time

DEVICE = "/dev/video10"
CONFIG = Path.home() / ".config/android-webcam-kde.json"


class CameraError(Exception):
    pass


class PhoneUnavailable(CameraError):
    pass


def notify(message):
    print(message, flush=True)
    try:
        sp.run(["notify-send", "-a", "Android Webcam", "-i", "camera-web",
                "Android Webcam", message], timeout=3)
    except (OSError, sp.TimeoutExpired):
        pass


def select_device(output, serial):
    devices = {}
    for line in output.splitlines():
        fields = line.split()
        if len(fields) >= 2 and fields[1] in {"device", "unauthorized", "offline", "no"}:
            devices[fields[0]] = fields[1]
    if not serial:
        if len(devices) > 1:
            raise CameraError("Multiple phones found. Set the ADB serial in widget settings.")
        serial = next(iter(devices), "")
    state = devices.get(serial)
    if state == "unauthorized":
        raise PhoneUnavailable("Unlock the phone and authorize USB debugging.")
    if state == "offline":
        raise PhoneUnavailable("Phone offline. Reconnect USB or wireless debugging.")
    if state == "no":
        raise CameraError("ADB lacks USB permissions. Check Android udev rules.")
    if state != "device":
        raise PhoneUnavailable("No matching phone. Connect USB or use adb connect for wireless debugging.")
    return serial


def list_cameras(devices, serial):
    device = select_device(devices, serial)
    result = sp.run(["scrcpy", "--serial", device, "--list-cameras"],
                    text=True, capture_output=True, timeout=15)
    cameras = re.findall(r"--camera-id=([\w.-]+)\s+\(([^,]+), (\d+x\d+)",
                         result.stdout + result.stderr)
    if not cameras:
        raise CameraError("No cameras reported. Check the phone connection and Android version.")
    return [{"value": "id:" + code, "label": f"ID {code} · {side} · {size}"}
            for code, side, size in cameras]


def command(config, serial):
    facing = config.get("facing", "back")
    size = config.get("size", "1920x1080")
    fps = config.get("fps", 30)
    if facing in ("back", "front"):
        camera = f"--camera-facing={facing}"
    elif re.fullmatch(r"id:[\w.-]+", facing):
        camera = "--camera-id=" + facing[3:]
    else:
        raise CameraError("Invalid camera selection.")
    if (size not in
            ("640x480", "1280x720", "1920x1080", "3840x2160")
            or type(fps) is not int or fps not in (15, 24, 30, 60)):
        raise CameraError("Invalid camera settings. Check the widget configuration.")
    return ["scrcpy", "--serial", serial, "--video-source=camera",
            camera, f"--camera-size={size}", f"--camera-fps={fps}",
            "--no-window", "--no-audio", "--no-control", f"--v4l2-sink={DEVICE}"]


def capturing():
    # VIDIOC_QUERYCAP, struct v4l2_capability (Linux x86_64).
    data = bytearray(104)
    with open(DEVICE, "rb", buffering=0) as video:
        fcntl.ioctl(video, 0x80685600, data)
    if data[16:48].split(b"\0")[0] != b"Android Webcam":
        raise CameraError("Unexpected device at video10. Check the loopback configuration.")
    caps = struct.unpack_from("=I", data, 88)[0]
    if caps & 3 not in (1, 2):
        raise CameraError("Enable exclusive_caps on the loopback device.")
    return bool(caps & 1)


def service_status(status):
    address = os.getenv("NOTIFY_SOCKET")
    if address:
        with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as bus:
            bus.sendto(b"READY=1\nSTATUS=" + status.encode(), address.replace("@", "\0", 1))


def ready():
    service_status("Live")
    notify("Camera is live.")


def supervise(args):
    with sp.Popen(args) as child:
        try:
            # Only probe during startup. Block on the child once streaming.
            for _ in range(150):
                if child.poll() is not None:
                    break
                if capturing():
                    ready()
                    child.wait()
                    raise CameraError("Camera stopped unexpectedly. Check the phone connection.")
                time.sleep(0.1)
            raise CameraError("Camera failed to start. Check Android 12+, camera access, size and FPS.")
        finally:
            if child.poll() is None:
                child.send_signal(signal.SIGINT)
                try:
                    child.wait(timeout=4)
                except sp.TimeoutExpired:
                    child.kill()


def adb_devices():
    return sp.check_output(["adb", "devices"], text=True, timeout=8)


def wait_for_phone(serial, reason):
    service_status("Waiting for phone")
    notify(f"{reason} Camera will start on connection. Click to cancel.")
    # ADB blocks on transport events. No periodic device enumeration.
    target = ["-s", serial] if serial else []
    sp.run(["adb", *target, "wait-for-device"], check=True)


def run_camera(config):
    # Pin the first selected transport so unplugging cannot open another phone.
    serial = config.get("serial", "")
    while True:
        try:
            serial = select_device(adb_devices(), serial)
        except PhoneUnavailable as reason:
            wait_for_phone(serial, reason)
            continue
        args = command(config, serial)
        if capturing():
            raise CameraError("Android Webcam is already in use by another producer.")
        try:
            supervise(args)
        except CameraError:
            try:
                select_device(adb_devices(), serial)
            except PhoneUnavailable as reason:
                wait_for_phone(serial, reason)
                continue
            # A connected device with a camera error requires user intervention.
            raise


def main():
    try:
        if sys.argv[1:2] == ["--list"]:
            print(json.dumps(list_cameras(adb_devices(), sys.argv[2])))
            return 0
        config = json.loads(CONFIG.read_text()) if CONFIG.exists() else {}
        run_camera(config)
    except KeyboardInterrupt:
        notify("Camera off.")
        return 0
    except sp.SubprocessError:
        notify("ADB failed. Check the Android debugging connection.")
    except OSError as error:
        notify(f"Check ADB, scrcpy and video10 permissions. {error}")
    except (ValueError, TypeError, AttributeError, CameraError) as error:
        notify(str(error))
    return 1


if __name__ == "__main__":
    sys.exit(main())

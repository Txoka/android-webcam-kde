# Android Webcam for Plasma 6

Use a phone as a webcam on Arch Linux x86_64. The panel button sits to the left of the system tray. Click once to start and again to stop. A green dot means the loopback sink is ready, amber means a transition is in progress, and red means the service failed. Hover for details.

## Install

Use Android 12 or later and enable debugging. Authorize this computer on the unlocked phone. On Arch, install the following packages with the headers for your running kernel.

```sh
sudo pacman -S --needed scrcpy android-tools v4l2loopback-dkms linux-headers v4l-utils \
  python libnotify qt6-base qt6-declarative qt6-tools gcc make pkgconf
make test
./install.sh
```

Run the installer as your normal user in Plasma. Only the driver step prompts for administrator authentication. It reserves /dev/video10 and writes android-webcam-kde.conf in both /etc/modules-load.d and /etc/modprobe.d. This configuration assumes a dedicated v4l2loopback module. If you already manage loopbacks, configure video10 yourself with label `Android Webcam` and exclusive capabilities, then run `./install.sh --user-only`.

The installer adds the widget to the primary bottom panel or the first available panel. If Plasma has cached an earlier version, log out and back in after upgrading. Rebuild the Qt plugin after incompatible Qt updates with `make -B && ./install.sh --user-only`.

## Connect and configure

- **USB** — Plug in the phone, enable USB debugging and accept the authorization prompt.
- **Wi-Fi** — On a trusted network, open Android's Wireless debugging page. Use `adb pair IP:PAIRING_PORT` with the pairing code, then `adb connect IP:DEBUG_PORT` with the separate connection port. Paired devices may reconnect via mDNS. If the address changes or discovery fails, reconnect with the current port. Disable wireless debugging when finished.
- **Multiple devices** — Run `adb devices`. Right-click the widget, choose Configure Android Webcam and enter the exact identifier from the first column. Leave it empty for a single device. Connecting the same phone twice counts as two devices.
- **Video** — Choose automatic rear or front, or click **List phone cameras** and select an individual camera ID in the Camera menu. The list shows facing and sensor dimensions. Android may expose logical cameras, duplicate modes or restricted IDs. A listed camera may not support the requested video resolution. Select resolution and frame rate in the same dialog. Settings apply at the next button start. Defaults are rear, 1920×1080 and 30 FPS. Use `scrcpy --list-camera-sizes` to investigate unsupported combinations. The phone determines which modes work.

Start the camera before selecting **Android Webcam** in Chrome or a WebRTC app. With exclusive capabilities, the device advertises output while idle and capture while streaming. Reload the page if its device list is stale. Audio is disabled. Choose a separate microphone.

## Operation and troubleshooting

The QML widget uses a Qt D-Bus plugin to watch systemd unit signals. It saves the selected settings to ~/.config/android-webcam-kde.json on start. The user service runs a Python supervisor that selects an authorized ADB transport and starts scrcpy without a window. During startup only, it checks capture capabilities for up to 15 seconds. It signals readiness to systemd, then blocks until scrcpy exits. Readiness does not measure continuous frame delivery. A stalled transport can take time to report a disconnect.

No login autostart or automatic camera restart is enabled. Reconnect and click to retry after an unexpected disconnect. The ADB server can stay running for other clients. To diagnose errors, use the commands below. The journal may include phone identifiers.

```sh
adb devices
systemctl --user status android-webcam.service
journalctl --user -u android-webcam.service -n 40
v4l2-ctl -d /dev/video10 -D
```

If video10 is missing, verify `dkms status` against `uname -r` and check for conflicting module options. The active Plasma user needs read and write access to the device.

## Tests and removal

`make test` builds the plugin and runs isolated Python tests. With the widget installed, one authorized phone connected and the camera off, run `tests/live.sh`. It checks the camera picker, exercises the Qt controller, reads 30 frames into /dev/null, stops the camera and restores the previous settings file. Do not change settings during the test.

Run `./uninstall.sh` to remove the panel widget, service, settings and driver configuration. The loaded module stays until reboot to avoid interrupting other clients. Use `./uninstall.sh --user-only` to preserve driver configuration. Neither mode removes system packages or ADB pairings.

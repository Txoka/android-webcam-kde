# Android Webcam for Plasma 6

Turn an Android phone into a Linux webcam from the KDE Plasma panel. The button starts scrcpy over USB or wireless ADB and makes **Android Webcam** available to video apps. No terminal window opens during capture. The default is the rear camera at **1920×1080, 30 FPS**.

**Tested on** Arch Linux x86_64, Plasma 6.8.4, Android 13 over USB, scrcpy 5.2 and v4l2loopback 0.15.4. Chromium captured a 1080p WebRTC frame. Wireless ADB selection has automated coverage but still needs a hardware test.

## Using the button

After installation, look immediately to the left of the system tray. Right-click the webcam icon and choose **Configure Android Webcam** to change the lens, resolution, frame rate or device.

| Indicator | State | Click action |
| --- | --- | --- |
| No dot | Off | Start the selected camera |
| Amber | Starting or stopping | Cancel startup or wait for shutdown |
| Green | Live | Stop capture |
| Red | Waiting for an authorized phone | Cancel the wait and turn off |
| Amber after an error | Camera setup failed | Clear the error without retrying |

**Red means the camera will start automatically when a phone connects.** Click once to cancel. With an empty serial, the first single authorized ADB device can start capture. Once streaming begins, the service remembers that serial until you turn it off. If the connection drops, it waits for the same transport. A wireless address or port change may require stopping and starting again.

## Install on Arch Linux

Download the **x86_64 .pkg.tar.zst** and **SHA256SUMS** from the [latest release](https://github.com/Txoka/android-webcam-kde/releases/latest). Open a terminal in the download directory and run these commands with just one version of the package present.

```sh
sha256sum -c SHA256SUMS
sudo pacman -U ./android-webcam-kde-*.pkg.tar.zst
android-webcam-setup
```

Install matching kernel headers first, for example `linux-headers` for the standard Arch kernel. Run setup as your desktop user. It asks for authentication to reserve /dev/video10 and adds the button to your panel. It assumes a dedicated v4l2loopback module. If you already manage loopbacks, see the source instructions below.

For upgrades, install the new package with `pacman -U` and log out and back in. There is no background updater. When switching from a source install, first run `./uninstall.sh --user-only` in your old checkout so local files do not override the package.

## Build from source

The installer targets Arch Linux with a Plasma 6 session and systemd user services. Install from source because the widget includes a native Qt plugin, a service and a kernel module configuration. Copying the widget directory alone will leave these components missing.

Use Android 12 or later and enable debugging. Authorize this computer on the unlocked phone. On Arch, install the following packages with the headers for your running kernel.

```sh
sudo pacman -S --needed scrcpy android-tools v4l2loopback-dkms linux-headers v4l-utils \
  git python ffmpeg libnotify qt6-base qt6-declarative qt6-tools gcc make pkgconf
git clone https://github.com/Txoka/android-webcam-kde.git
cd android-webcam-kde
make test
./install.sh
```

Run the installer as your normal user in Plasma. Only the driver step prompts for administrator authentication. It reserves /dev/video10 and writes android-webcam-kde.conf in both /etc/modules-load.d and /etc/modprobe.d. This configuration assumes a dedicated v4l2loopback module. If you already manage loopbacks, configure video10 yourself with label `Android Webcam` and exclusive capabilities, then run `./install.sh --user-only`.

The installer adds the widget to the primary bottom panel or the first available panel. If Plasma has cached an earlier version, log out and back in after upgrading. Rebuild the Qt plugin after incompatible Qt updates with `make -B && ./install.sh --user-only`.

## Native USB webcam without debugging

On a [supported Android phone](https://source.android.com/docs/core/camera/webcam), use a data cable and select **Webcam** in the phone's USB preferences. You can select that webcam directly in a video app without installing this project.

To use the panel button and keep the same **Android Webcam** output, open the widget settings, click **Refresh USB webcams** and choose the matching USB identifier under **Source**. FFmpeg forwards that input to the loopback device without ADB. Choose the lens on the phone. The button stops forwarding, while apps can still access the original USB device. USB entries include other webcams, so check the device before starting. This mode requires a stable `/dev/v4l/by-id/usb-*-video-index0` link. Hardware validation is pending.

## Connect and configure scrcpy

- **USB** — Plug in the phone, enable USB debugging and accept the authorization prompt.
- **Wi-Fi** — On a trusted network, open Android's Wireless debugging page. Use `adb pair IP:PAIRING_PORT` with the pairing code, then `adb connect IP:DEBUG_PORT` with the separate connection port. Paired devices may reconnect via mDNS. If the address changes or discovery fails, reconnect with the current port. Disable wireless debugging when finished.
- **Multiple devices** — Run `adb devices`. Right-click the widget, choose Configure Android Webcam and enter the exact identifier from the first column. Leave it empty for a single device. Connecting the same phone twice counts as two devices.
- **Video** — Choose automatic rear or front, or click **List phone cameras** and select an individual camera ID in the Camera menu. The list shows facing and sensor dimensions. Android may expose logical cameras, duplicate modes or restricted IDs. A listed camera may not support the requested video resolution. Select resolution and frame rate in the same dialog. Settings apply at the next button start. Defaults are rear, 1920×1080 and 30 FPS. Use `scrcpy --list-camera-sizes` to investigate unsupported combinations. The phone determines which modes work.

Start the camera before selecting **Android Webcam** in Chrome or a WebRTC app. With exclusive capabilities, the device advertises output while idle and capture while streaming. Reload the page if its device list is stale. Audio is disabled. Choose a separate microphone.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Phone missing or unauthorized | Run `adb devices`, unlock the phone and accept the debugging prompt. Check the saved serial if you changed transports. |
| Camera starts and immediately stops | Close other camera apps. Try automatic rear at 1280×720 and 30 FPS. |
| Browser cannot find the camera | Wait for green, reload the page and check the site’s camera permissions. |
| Red dot stays visible | Check the selected ADB serial and authorize the phone. Click once to cancel waiting. |

## How it works

The QML widget uses a Qt D-Bus plugin to watch systemd unit signals. It saves the selected settings to ~/.config/android-webcam-kde.json on start. The user service runs a Python supervisor that selects an authorized ADB transport and starts scrcpy without a window. During startup only, it checks capture capabilities for up to 15 seconds. While waiting, it blocks on `adb wait-for-device`. The user service can be active while waiting. The widget watches both `ActiveState` and `StatusText` and turns green when the loopback sink is ready. During capture the supervisor blocks until scrcpy exits. Readiness does not measure continuous frame delivery. A stalled transport can take time to report a disconnect.

The camera stays off at login. The ADB server can stay running for other clients. To diagnose errors, use the commands below. The journal may include phone identifiers.

```sh
adb devices
systemctl --user show android-webcam.service -p ActiveState -p StatusText
journalctl --user -u android-webcam.service -n 40
v4l2-ctl -d /dev/video10 -D
```

If video10 is missing, verify `dkms status` against `uname -r` and check for conflicting module options. The active Plasma user needs read and write access to the device.

## Tests

`make test` builds the plugin and runs isolated Python tests. With the widget installed, one authorized phone connected and the camera off, run `tests/live.sh`. It checks the camera picker, exercises the Qt controller, reads 30 frames into /dev/null, stops the camera and restores the previous settings file. Do not change settings during the test.

To test cancellation, disconnect all ADB devices and click the button once. After the red dot appears, run `tests/waiting.sh`. The test clicks through the Qt controller and checks that the unit becomes inactive without another start attempt.

## Uninstall

For the Arch package, run `android-webcam-setup --remove` before `sudo pacman -R android-webcam-kde`.

For source installs, run `./uninstall.sh` to remove the panel widget, service, settings and driver configuration. The loaded module stays until reboot to avoid interrupting other clients. Use `./uninstall.sh --user-only` to preserve driver configuration. Neither mode removes system packages or ADB pairings.

## Releases

Pushes to main and pull requests run the Arch build and tests. Push a tag such as `v1.1.0` on a tested commit to publish a GitHub release. The workflow derives the Arch package and bundled widget versions from the tag and uploads the package with SHA256SUMS.

## License

[MIT](LICENSE).

### AUR publishing

After a successful tagged release, GitHub Actions downloads the source archive, generates the AUR PKGBUILD and .SRCINFO, verifies the checksum and pushes only those two files to the AUR. The publishing step uses the repository secret `AUR_SSH_PRIVATE_KEY`. Its public key must be registered in the maintainer’s AUR profile. If publication fails, run **Build and release** manually on **main** to sync the latest GitHub release. The retry does not create another release.

To check the recipe locally on Arch, run `packaging/prepare-aur.sh v1.1.0` and then `makepkg` in `build/aur`.

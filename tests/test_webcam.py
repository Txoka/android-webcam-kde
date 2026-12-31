import unittest
from unittest.mock import patch

import webcam as cam


class WebcamTests(unittest.TestCase):
    def test_defaults(self):
        args = cam.command({}, "USB123")
        for value in ("--camera-facing=back", "--camera-size=1920x1080",
                      "--camera-fps=30", "--no-audio", "--no-window",
                      "--v4l2-sink=/dev/video10"):
            self.assertIn(value, args)

    def test_wireless_selection(self):
        config = dict(serial="phone:5555", facing="front", size="1280x720", fps=24)
        args = cam.command(config, cam.select_device("usb device\nphone:5555 device", config["serial"]))
        self.assertEqual(args[2], "phone:5555")
        for value in ("--camera-facing=front", "--camera-size=1280x720", "--camera-fps=24"):
            self.assertIn(value, args)

    @patch("webcam.sp.run")
    def test_camera_picker(self, run):
        run.return_value.stdout = "    --camera-id=2    (back, 3264x2448, fps={15, 30})"
        run.return_value.stderr = ""
        cameras = cam.list_cameras("phone device", "")
        self.assertEqual(cameras[0]["label"], "ID 2 · back · 3264x2448")
        args = cam.command({"facing": cameras[0]["value"]}, "phone")
        self.assertIn("--camera-id=2", args)
        self.assertFalse(any(arg.startswith("--camera-facing") for arg in args))

    def test_device_errors(self):
        for devices, error in [("", "No matching"), ("x unauthorized", "authorize"),
                               ("x offline", "offline"), ("a device\nb device", "Multiple"),
                               ("x no permissions", "permissions")]:
            with self.subTest(devices=devices), self.assertRaisesRegex(cam.CameraError, error):
                cam.select_device(devices, "")

    def test_invalid_settings(self):
        for config in [dict(fps=0), dict(facing="rear"), dict(size="--help")]:
            with self.assertRaises(cam.CameraError):
                cam.command(config, "x")

    @patch("webcam.ready")
    @patch("webcam.capturing", return_value=True)
    @patch("webcam.sp.Popen")
    def test_disconnect(self, popen, capture, ready):
        child = popen.return_value.__enter__.return_value
        child.poll.side_effect = [None, 2]
        child.wait.return_value = 2
        with self.assertRaisesRegex(cam.CameraError, "unexpectedly"):
            cam.supervise(["scrcpy"])
        ready.assert_called_once()
        child.wait.assert_called_once()

    @patch("webcam.ready")
    @patch("webcam.sp.Popen")
    def test_failed_start(self, popen, ready):
        popen.return_value.__enter__.return_value.poll.return_value = 1
        with self.assertRaisesRegex(cam.CameraError, "failed to start"):
            cam.supervise(["scrcpy"])
        ready.assert_not_called()

    @patch("webcam.adb_devices", side_effect=["", "phone device"])
    @patch("webcam.wait_for_phone")
    @patch("webcam.capturing", return_value=False)
    @patch("webcam.supervise", side_effect=KeyboardInterrupt)
    def test_wait_then_start(self, supervise, capture, wait, devices):
        with self.assertRaises(KeyboardInterrupt):
            cam.run_camera({})
        wait.assert_called_once()
        self.assertEqual(supervise.call_args.args[0][2], "phone")

    @patch("webcam.adb_devices", side_effect=["a device", "b device", "a device\nb device"])
    @patch("webcam.wait_for_phone")
    @patch("webcam.capturing", return_value=False)
    @patch("webcam.supervise", side_effect=[cam.CameraError("disconnect"), KeyboardInterrupt])
    def test_reconnect_same_phone(self, supervise, capture, wait, devices):
        with self.assertRaises(KeyboardInterrupt):
            cam.run_camera({})
        self.assertEqual(wait.call_args.args[0], "a")
        self.assertEqual([call.args[0][2] for call in supervise.call_args_list], ["a", "a"])

    @patch("webcam.adb_devices", return_value="a device")
    @patch("webcam.wait_for_phone")
    @patch("webcam.capturing", return_value=False)
    @patch("webcam.supervise", side_effect=cam.CameraError("unsupported mode"))
    def test_no_retry_for_camera_error(self, supervise, capture, wait, devices):
        with self.assertRaisesRegex(cam.CameraError, "unsupported mode"):
            cam.run_camera({})
        wait.assert_not_called()

    def test_native_usb(self):
        args = cam.usb_command({"usb": "usb-Android_Webcam-video-index0"})
        self.assertIn("/dev/v4l/by-id/usb-Android_Webcam-video-index0", args)
        self.assertEqual(args[0], "ffmpeg")
        self.assertEqual(args[-1], cam.DEVICE)
        self.assertIn("1920x1080", args)
        self.assertIn("30", args)
        with self.assertRaises(cam.CameraError):
            cam.usb_command({"usb": "usb-x/../../video10-video-index0"})

    @patch("webcam.adb_devices", side_effect=AssertionError)
    @patch("webcam.sp.run", side_effect=KeyboardInterrupt)
    @patch("webcam.notify")
    @patch("webcam.service_status")
    def test_native_wait_does_not_use_adb(self, status, notify, run, adb):
        with self.assertRaises(KeyboardInterrupt):
            cam.run_usb({"usb": "usb-test-missing-video-index0"})
        status.assert_called_once_with("Waiting for phone")
        self.assertEqual(run.call_args.args[0][:2], ["udevadm", "wait"])

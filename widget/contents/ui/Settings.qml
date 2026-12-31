import QtQuick
import "backend" as Backend
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property string cfg_usb
    property var usbDevices: scanner.usbDevices()
    property string cfg_facing
    property string cfg_size
    property int cfg_fps
    property alias cfg_serial: serial.text

    property var available: []
    property bool scanning: false
    property string scanResult: ""
    readonly property var choices: {
        const items = [{value: "back", label: "Rear (automatic)"},
                       {value: "front", label: "Front (automatic)"}].concat(available)
        if (cfg_facing.startsWith("id:") && !items.some(x => x.value === cfg_facing))
            items.push({value: cfg_facing, label: "Camera ID " + cfg_facing.slice(3)})
        return items
    }

    Backend.WebcamController {
        id: scanner
        onScanned: function(cameras) {
            page.available = cameras
            page.scanning = false
            page.scanResult = cameras.length ? cameras.length + " cameras found" : "No cameras found"
        }
    }

    Kirigami.FormLayout {
        QQC.ComboBox {
            Kirigami.FormData.label: "Source"
            model: ["scrcpy (USB or wireless ADB)"].concat(page.usbDevices)
            currentIndex: page.cfg_usb ? model.indexOf(page.cfg_usb) : 0
            displayText: currentIndex < 0 ? page.cfg_usb + " (disconnected)" : currentText
            onActivated: page.cfg_usb = currentIndex > 0 ? currentText : ""
        }
        QQC.Button {
            text: "Refresh USB webcams"
            onClicked: {
                page.usbDevices = scanner.usbDevices()
                if (!page.usbDevices.length)
                    page.scanResult = "No USB webcam found. Select Webcam on the phone first."
                else
                    page.scanResult = "Select the USB device under Source."
            }
        }
        QQC.Label {
            visible: !!page.cfg_usb
            text: "Native USB mode · Select the lens on the phone."
        }
        QQC.ComboBox {
            visible: !page.cfg_usb
            Kirigami.FormData.label: "Camera"
            model: page.choices
            textRole: "label"
            currentIndex: page.choices.findIndex(x => x.value === page.cfg_facing)
            onActivated: page.cfg_facing = page.choices[currentIndex].value
        }
        QQC.Button {
            visible: !page.cfg_usb
            text: page.scanning ? "Looking for cameras…" : "List phone cameras"
            enabled: !page.scanning
            onClicked: {
                page.scanning = true
                scanner.scan(serial.text)
            }
        }
        QQC.Label { text: page.scanResult; visible: text.length > 0 }
        QQC.ComboBox {
            Kirigami.FormData.label: "Resolution"
            model: ["640x480", "1280x720", "1920x1080", "3840x2160"]
            currentIndex: model.indexOf(page.cfg_size)
            onActivated: page.cfg_size = currentText
        }
        QQC.ComboBox {
            Kirigami.FormData.label: "Frames per second"
            model: [15, 24, 30, 60]
            currentIndex: model.indexOf(page.cfg_fps)
            onActivated: page.cfg_fps = Number(currentText)
        }
        QQC.TextField {
            visible: !page.cfg_usb
            id: serial
            Kirigami.FormData.label: "ADB serial"
            placeholderText: "Automatic (one device)"
        }
        QQC.Label { text: "Changes apply the next time you start the camera." }
    }
}

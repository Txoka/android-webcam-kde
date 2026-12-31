import QtQuick
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property string cfg_facing
    property string cfg_size
    property int cfg_fps
    property alias cfg_serial: serial.text

    Kirigami.FormLayout {
        QQC.ComboBox {
            Kirigami.FormData.label: "Camera"
            model: ["Rear", "Front"]
            currentIndex: page.cfg_facing === "front" ? 1 : 0
            onActivated: page.cfg_facing = currentIndex ? "front" : "back"
        }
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
            id: serial
            Kirigami.FormData.label: "ADB serial"
            placeholderText: "Automatic (one device)"
        }
        QQC.Label { text: "Changes apply the next time you start the camera." }
    }
}

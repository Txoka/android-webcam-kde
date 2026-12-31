import QtQuick
import "backend" as Backend

Item {
    property bool acknowledged: false
    Backend.WebcamController {
        onChanged: {
            console.warn("Camera", state)
            if (!acknowledged && state === "waiting") {
                acknowledged = true
                toggle("back", "1920x1080", 30, "missing-test-device")
            } else if (acknowledged && state === "deactivating") {
                return
            } else if (acknowledged && state === "inactive") {
                Qt.exit(0)
            } else {
                Qt.exit(1)
            }
        }
    }
    Timer { running: true; interval: 5000; onTriggered: Qt.exit(1) }
}

import QtQuick
import "backend" as Backend

Item {
    Backend.WebcamController {
        id: camera
        onChanged: console.warn("Camera", state)
    }
    property int phase: 0
    Timer {
        interval: 200
        running: true
        repeat: true
        onTriggered: {
            if (phase === 0 && camera.state === "failed") {
                phase = -1
                camera.toggle("back", "1920x1080", 30, "")
            } else if (phase <= 0 && camera.state === "inactive") {
                phase = 1
                camera.toggle("back", "1920x1080", 30, "")
            } else if (phase === 1 && camera.state === "active") {
                phase++
                stopTimer.start()
            } else if (phase === 2 && camera.state === "inactive") {
                console.warn("PASS")
                Qt.exit(0)
            }
        }
    }
    Timer {
        id: stopTimer
        interval: 5000
        onTriggered: camera.toggle("back", "1920x1080", 30, "")
    }
}

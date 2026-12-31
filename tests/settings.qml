import QtQuick
import "."

Settings {
    id: page
    cfg_facing: "front"
    cfg_size: "1920x1080"
    cfg_fps: 30
    function findButton(item) {
        if (item.text === "List phone cameras")
            return item
        for (const child of item.children) {
            const result = findButton(child)
            if (result) return result
        }
    }
    Component.onCompleted: Qt.callLater(() => findButton(page).clicked())
    onAvailableChanged: {
        if (available.length) {
            console.warn("Cameras found", available.length)
            Qt.callLater(() => Qt.exit(choices.length === available.length + 2 ? 0 : 1))
        }
    }
}

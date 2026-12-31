import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "backend" as Backend

PlasmoidItem {
    id: root
    Backend.WebcamController { id: camera }
    readonly property bool live: camera.state === "active"
    readonly property bool busy: ["activating", "deactivating", "loading"].includes(camera.state)
    Plasmoid.icon: "camera-web-symbolic"
    toolTipMainText: "Android Webcam"
    toolTipSubText: live ? "Live · Click to stop"
        : busy ? camera.state : camera.state === "failed" ? "Stopped · Click to retry" : "Off · Click to start"
    function toggle() {
        const c = Plasmoid.configuration
        camera.toggle(c.facing, c.size, c.fps, c.serial)
    }
    Plasmoid.onActivated: root.toggle()
    preferredRepresentation: fullRepresentation
    fullRepresentation: MouseArea {
        Layout.preferredWidth: 24
        Layout.preferredHeight: Layout.preferredWidth
        hoverEnabled: true
        onClicked: root.toggle()
        Accessible.role: Accessible.Button
        Accessible.name: root.toolTipMainText + " " + root.toolTipSubText
        Accessible.onPressAction: root.toggle()
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height, 16)
            height: width
            source: Qt.resolvedUrl("webcam.svg")
            isMask: true
            active: parent.containsMouse
            Rectangle {
                visible: root.live || root.busy || camera.state === "failed"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: 6
                height: width
                radius: width / 2
                color: root.live ? "#25d57c" : root.busy ? "#ffc04a" : "#ff5353"
                border.color: Kirigami.Theme.backgroundColor
            }
        }
    }
}

const id = "io.github.txoka.androidwebcam"
const allPanels = panels()
if (removeWidget) {
    for (const p of allPanels)
        for (const w of p.widgets())
            if (w.type === id) w.remove()
} else if (!allPanels.some(p => p.widgets().some(w => w.type === id))) {
    const panel = allPanels.find(p => p.screen === 0 && p.location === "bottom") || allPanels[0]
    if (panel) {
        const tray = panel.widgets().find(w => w.type === "org.kde.plasma.systemtray")
        const index = tray ? tray.index : panel.widgetIds.length
        const camera = panel.addWidget(id)
        camera.index = index
        print("Camera widget index " + camera.index)
    } else print("No panel found. Add Android Webcam manually.")
}

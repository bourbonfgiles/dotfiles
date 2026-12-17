import Quickshell
import Quickshell.Wayland
import QtQuick

// Animated synthwave wallpaper: os_build's layers (synthwave.py with a
// layers_dir) under synthwave.frag, at 60 fps. hyprlock and GDM keep the still
// synthwave.png.
Variants {
    model: Quickshell.screens

    PanelWindow {
        required property var modelData
        screen: modelData
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "quickshell-wallpaper" // under the panels: layer rule in hyprland.lua
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "black"

        readonly property string dir: "file:///usr/share/backgrounds/os_build/synthwave/"

        ShaderEffect {
            id: fx
            anchors.fill: parent
            property real time: 0
            property vector2d res: Qt.vector2d(width, height)
            property var back: Image { source: dir + "back.png"; visible: false }
            property var aux: Image { source: dir + "aux.png"; visible: false }
            fragmentShader: dir + "synthwave.frag.qsb"
        }

        // 60 fps, not the monitor's 240: the motion is slow. 10 fps while windows
        // cover part of the free area; stopped when they cover almost all of it,
        // under a fullscreen window or the theatre, or while a game is open. Time wraps at the
        // shader's LOOP (60 s), where every motion is back where it started.
        readonly property real covered: Hypr.cover[modelData.name] || 0
        readonly property int fps: Hypr.paused || Hypr.game || Hypr.theatre || covered > 0.9 ? 0 : covered > 0 ? 10 : 60
        Timer {
            readonly property real start: Date.now()
            interval: 1000 / Math.max(1, fps); running: fps > 0; repeat: true
            onTriggered: fx.time = ((Date.now() - start) / 1000) % 60
        }
    }
}

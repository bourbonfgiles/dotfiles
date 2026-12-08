import Quickshell
import QtQuick

// The build panel's ask box while you type (Alt+X): a real window, as a layer
// can't take the keyboard from SC2. hyprland.lua's sc2-ask rule floats it over
// the box in the panel and keeps it focused; Enter asks, Esc cancels, and
// closing it hands the keyboard back to SC2.
LazyLoader {
    active: Sc2.asking

    FloatingWindow {
        title: "sc2-ask"
        implicitWidth: 560
        implicitHeight: 40
        color: Theme.surface
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.color: Theme.accent
            radius: Theme.radius / 2
        }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            verticalAlignment: TextInput.AlignVCenter
            font { family: Theme.mono; pointSize: Theme.size + 2 }
            color: Theme.bright
            clip: true
            focus: true
            Keys.onReturnPressed: { const t = text; Sc2.asking = false; Sc2.submit(t) }
            Keys.onEnterPressed: { const t = text; Sc2.asking = false; Sc2.submit(t) }
            Keys.onEscapePressed: Sc2.asking = false
            Text {
                visible: !input.text
                anchors.verticalCenter: parent.verticalCenter
                font: input.font
                color: Theme.muted
                text: "What did you scout?  / your plan   or: cheese"
            }
        }
    }
}

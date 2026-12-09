import Quickshell
import QtQuick

// A flyout under a bar button: { header }, { sep: true } and { label, key, cmd }
// rows. Closes on a choice, or hold ms after the pointer leaves it.
PopupWindow {
    id: menu
    required property Item button
    property var items: []
    property int hold: 1200
    function toggle() { visible = !visible }

    anchor { item: menu.button; edges: Edges.Bottom; gravity: Edges.Bottom }
    visible: false
    color: "transparent"
    implicitWidth: 330
    implicitHeight: list.implicitHeight + 12 + 8

    Timer { interval: menu.hold; running: menu.visible && !hover.hovered; onTriggered: menu.visible = false }

    Rectangle {
        anchors { fill: parent; topMargin: 8 }
        color: Theme.solid
        border.color: Theme.overlay
        radius: Theme.radius
        HoverHandler { id: hover }

        Column {
            id: list
            x: 6; y: 6
            width: parent.width - 12
            Repeater {
                model: menu.items
                delegate: Item {
                    id: row
                    required property var modelData
                    width: list.width
                    height: modelData.sep ? 9 : 28

                    Rectangle {
                        visible: !!row.modelData.sep
                        anchors.centerIn: parent
                        width: parent.width; height: 1
                        color: Theme.overlay
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: pick.containsMouse ? Theme.surface : "transparent"
                    }
                    Text {
                        visible: !row.modelData.sep
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label || row.modelData.header || ""
                        color: row.modelData.header ? Theme.yellow : pick.containsMouse ? Theme.accent : Theme.fg
                        font { family: Theme.ui; pixelSize: row.modelData.header ? 13 : 14; bold: !!row.modelData.header }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: row.modelData.key || ""
                        color: pick.containsMouse ? Theme.fg : Theme.muted
                        font { family: Theme.ui; pixelSize: 13 }
                    }
                    MouseArea {
                        id: pick
                        anchors.fill: parent
                        enabled: !!row.modelData.cmd
                        hoverEnabled: true
                        onClicked: { menu.visible = false; Theme.run(row.modelData.cmd) }
                    }
                }
            }
        }
    }
}

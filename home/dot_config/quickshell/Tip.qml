import Quickshell
import QtQuick

// A tooltip under an item of the bar, made only while it shows.
LazyLoader {
    id: tip
    required property Item item
    property string text
    property bool shown
    active: shown && text !== ""

    PopupWindow {
        anchor { item: tip.item; edges: Edges.Bottom; gravity: Edges.Bottom }
        visible: true
        color: "transparent"
        implicitWidth: body.implicitWidth + 24
        implicitHeight: body.implicitHeight + 16 + 8
        Rectangle {
            anchors { fill: parent; topMargin: 8 }
            color: Theme.solid
            border.color: Theme.overlay
            radius: Theme.radius
            Text {
                id: body
                anchors.centerIn: parent
                text: tip.text
                textFormat: Text.PlainText
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 13 }
            }
        }
    }
}

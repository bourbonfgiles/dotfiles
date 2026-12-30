import QtQuick

// A frosted strip of the bar's chips; the bar between the strips stays clear.
Rectangle {
    default property alias chips: content.data
    implicitHeight: Theme.barHeight
    color: Theme.pill
    border.color: Theme.overlay
    radius: Theme.radius
    Item { id: content; anchors { fill: parent; leftMargin: 6; rightMargin: 6 } }
}

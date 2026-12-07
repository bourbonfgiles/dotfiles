import QtQuick

// A group of the bar's chips on one frosted pill; the bar between stays clear.
Rectangle {
    default property alias chips: row.data
    visible: row.implicitWidth > 0 // any chip showing
    implicitWidth: row.implicitWidth + 12
    implicitHeight: Theme.barHeight
    color: Theme.pill
    border.color: Theme.overlay
    radius: Theme.radius
    Row { id: row; x: 6; height: parent.height }
}

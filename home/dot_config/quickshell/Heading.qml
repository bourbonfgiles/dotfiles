import QtQuick

// A section heading: name, optional detail, then a rule to the right edge.
Item {
    property string name
    property string detail
    width: parent.width
    implicitHeight: label.height + 20

    Text {
        id: label
        y: 14
        font { family: Theme.mono; pointSize: Theme.size }
        color: Theme.blue
        textFormat: Text.StyledText
        text: name + (detail ? " <font color='" + Theme.muted + "'>" + detail + "</font>" : "")
    }
    Rectangle {
        x: label.width + 8; width: parent.width - x; height: 1
        y: label.y + label.height / 2
        color: Theme.muted
    }
}

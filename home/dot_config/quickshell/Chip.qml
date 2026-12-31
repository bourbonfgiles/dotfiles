import Quickshell
import QtQuick

// One item in the bar: a label (Nerd Font glyphs welcome) with clicks, scroll
// and a tooltip. Hidden while its text is empty.
Item {
    id: chip
    property string text
    property color color: Theme.fg
    property color fill: "transparent"
    property bool bold: false
    property real size: 15 // px
    property string tip
    signal clicked()
    signal rightClicked()
    signal scrolled(int step) // +1 up, -1 down

    visible: text !== ""
    implicitWidth: label.implicitWidth + 16
    implicitHeight: Theme.barHeight

    Rectangle {
        anchors { fill: parent; topMargin: 5; bottomMargin: 5 }
        radius: Theme.radius
        color: chip.fill
    }
    Text {
        id: label
        anchors.centerIn: parent
        text: chip.text
        textFormat: Text.PlainText
        color: area.containsMouse && chip.fill === "transparent" ? Qt.lighter(chip.color, 1.25) : chip.color
        font { family: Theme.ui; pixelSize: chip.size; bold: chip.bold; features: { "tnum": 1 } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? chip.rightClicked() : chip.clicked()
        onWheel: w => chip.scrolled(w.angleDelta.y > 0 ? 1 : -1)
    }
    Tip { item: chip; text: chip.tip; shown: area.containsMouse }
}

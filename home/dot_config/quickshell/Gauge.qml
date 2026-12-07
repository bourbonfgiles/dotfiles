import QtQuick
import QtQuick.Shapes

// A half-circle dial with a needle, 0-100. The needle glides
// between samples, so it moves at the monitor's refresh rate.
Item {
    property real value
    property real shown: value
    Behavior on shown { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    width: 120; height: 64

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.fg
            strokeWidth: 1
            fillColor: "transparent"
            PathAngleArc { centerX: 60; centerY: 63; radiusX: 59; radiusY: 59; startAngle: 180; sweepAngle: 180 }
        }
    }
    Rectangle { // needle, pivoting at the dial's centre
        x: 60; y: 63 - height / 2
        width: 54; height: 1.5
        antialiasing: true
        color: Theme.fg
        transformOrigin: Item.Left
        rotation: 180 + 180 * Math.max(0, Math.min(100, shown)) / 100
    }
}

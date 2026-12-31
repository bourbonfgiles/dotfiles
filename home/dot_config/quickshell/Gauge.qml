import QtQuick
import QtQuick.Shapes

// A half-circle dial with a needle, 0-100. The needle glides
// between samples, so it moves at the monitor's refresh rate. Sized by its width.
Item {
    id: gauge
    readonly property real r: width / 2
    property real value
    property real shown: value
    Behavior on shown { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    width: 120; height: r + 4

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.fg
            strokeWidth: 1
            fillColor: "transparent"
            PathAngleArc { centerX: gauge.r; centerY: gauge.r + 3; radiusX: gauge.r - 1; radiusY: gauge.r - 1; startAngle: 180; sweepAngle: 180 }
        }
    }
    Rectangle { // needle, pivoting at the dial's centre
        x: gauge.r; y: gauge.r + 3 - height / 2
        width: gauge.r * 0.9; height: 1.5
        antialiasing: true
        color: Theme.fg
        transformOrigin: Item.Left
        rotation: 180 + 180 * Math.max(0, Math.min(100, shown)) / 100
    }
}

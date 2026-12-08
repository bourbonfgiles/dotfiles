import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II counters (Sc2.qml), left of the game window, mirroring
// Checkpoints.qml on the right: anti-cheese (single units) on top, armies
// (compositions) below. The one for this stage of the game is lit: single
// units until mid game, armies from then on. Each row: their units in yellow,
// your answers in green, what not to build crossed out in red.
PanelWindow {
    id: panel
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-sc2-counters"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true }
    margins { top: Theme.barZone + Theme.gapOuter; bottom: Theme.gapOuter; left: Theme.panelEdge }
    // From the screen edge to popout_gap short of the game window.
    implicitWidth: Sc2.window ? Sc2.window.at[0] - Theme.panelEdge - (Theme.panelZone + Theme.gapOuter - Theme.panelWidth) : Theme.panelWidth
    color: Theme.solid
    mask: Region {}
    visible: Sc2.onScreen && Sc2.inGame && Sc2.counters.length > 0

    readonly property bool armies: Sc2.phaseIndex >= Math.ceil(Sc2.phases.length / 2)

    Column {
        x: 28; y: 20; width: panel.width - 56
        spacing: 10
        Repeater {
            model: [false, true]
            Column {
                id: chart
                required property bool modelData
                readonly property var rows: Sc2.counters.filter(c => c.army === modelData)
                readonly property bool lit: modelData === panel.armies
                visible: rows.length > 0
                width: parent.width
                spacing: 6
                opacity: lit ? 1 : 0.4
                Behavior on opacity { NumberAnimation { duration: 400 } }
                Heading {
                    name: chart.modelData ? "ARMIES" : "ANTI-CHEESE"
                    detail: chart.modelData ? "their army, from mid game" : "their units, early game"
                }
                Repeater {
                    model: chart.rows
                    Rectangle {
                        id: row
                        required property var modelData
                        width: parent.width; height: 80
                        radius: Theme.radius / 2
                        color: "transparent"; border { width: 1; color: Theme.overlay }
                        Row {
                            x: 10; y: 6; spacing: 8
                            Text {
                                visible: row.modelData.name !== ""
                                y: 18; width: 190; elide: Text.ElideRight
                                font { family: Theme.mono; pointSize: Theme.size + 3 }
                                color: Theme.yellow; text: row.modelData.name
                            }
                            Repeater {
                                model: row.modelData.them
                                Pick { required property string modelData; name: modelData; tint: Theme.yellow }
                            }
                            Text {
                                y: 14; width: 36; horizontalAlignment: Text.AlignHCenter
                                font { family: Theme.mono; pointSize: Theme.size + 6 }
                                color: Theme.muted; text: Theme.glyph(0x2192)
                            }
                            Repeater {
                                model: row.modelData.good
                                Pick { required property string modelData; name: modelData; tint: Theme.green }
                            }
                        }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 10; y: 6; spacing: 8
                            visible: row.modelData.bad.length > 0
                            Text {
                                y: 16; font { family: Theme.mono; pointSize: Theme.size + 3 }
                                color: Theme.red; text: "not"
                            }
                            Repeater {
                                model: row.modelData.bad
                                Pick { required property string modelData; name: modelData; tint: Theme.red; crossed: true }
                            }
                        }
                    }
                }
            }
        }
    }

    // One unit: its icon and its name underneath, crossed out when not to build.
    component Pick: Column {
        property string name
        property color tint
        property bool crossed: false
        width: 74; spacing: 0
        Item {
            width: parent.width; height: 52
            Sc2Icon { id: icon; anchors.horizontalCenter: parent.horizontalCenter; size: 52; name: parent.parent.name; color: parent.parent.tint }
            Text {
                visible: parent.parent.crossed
                anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 6
                font { family: Theme.mono; pointSize: Theme.size + 4; bold: true }
                color: Theme.red; text: Theme.glyph(0x2715)
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter; width: parent.width
            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            font { family: Theme.mono; pointSize: Theme.size - 3 }
            color: parent.tint; text: icon.label
        }
    }
}

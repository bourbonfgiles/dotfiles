import Quickshell
import Quickshell.Wayland
import QtQuick
import qs

// After a StarCraft II game, where the checkpoints were: the game graded
// against the targets (Sc2.report, from ../report.py), minute by minute,
// with the biggest gap picked out as the focus for the next game. Closes after
// 30 s (the focus stays on the NOW card) or when the next game starts.
PanelWindow {
    id: panel
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-sc2-report"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; right: true }
    margins { top: Theme.barZone + Theme.gapOuter; bottom: Theme.gapOuter; right: Theme.panelEdge }
    implicitWidth: Sc2.window ? screen.width - Theme.panelEdge - Sc2.window.at[0] - Sc2.window.size[0] -
        (Theme.panelZone + Theme.gapOuter - Theme.panelWidth) : Theme.panelWidth
    color: Theme.solid
    mask: Region {}
    visible: Sc2.onScreen && !Sc2.inGame && report !== null && !expired

    readonly property var report: Sc2.report
    property bool expired: false
    onReportChanged: { expired = false; if (report) closer.restart() }
    Timer { id: closer; interval: 30000; onTriggered: panel.expired = true }
    readonly property var whats: [["drones", Sc2.workers.toUpperCase(), Theme.green], ["army", "ARMY SUPPLY", Theme.orange],
        ["queens", "QUEENS", Theme.green], ["bases", "BASES", Theme.green]]
    readonly property var times: report ? [...new Set(report.rows.map(r => r.time))] : []
    readonly property var gradeColor: ({ good: Theme.green, close: Theme.yellow, low: Theme.red, none: Theme.muted })
    function cell(time, what) { return report ? report.rows.find(r => r.time === time && r.what === what) || null : null }
    // The focus for next game (Sc2.focus), with what you had.
    readonly property var focus: Sc2.focusOf(report)

    Column {
        x: 28; y: 20; width: panel.width - 56
        spacing: 14
        visible: panel.report !== null

        Text {
            font { family: Theme.mono; pointSize: Theme.size + 8; bold: true }
            color: panel.report && panel.report.result === "Victory" ? Theme.green : Theme.red
            text: panel.report ? panel.report.result + "  " + panel.report.length : ""
        }
        Text {
            font { family: Theme.mono; pointSize: Theme.size + 2 }
            color: Theme.muted
            text: panel.report ? panel.report.you + " vs " + panel.report.them : ""
        }

        // Next game's focus: one thing, the biggest gap.
        Rectangle {
            visible: panel.focus !== null
            width: parent.width; height: 120; radius: Theme.radius
            color: Qt.alpha(Theme.orange, 0.15); border { width: 2; color: Theme.orange }
            Column {
                x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Text { font { family: Theme.mono; pointSize: Theme.size }
                    color: Theme.orange; text: "NEXT GAME, FOCUS ON" }
                Text {
                    font { family: Theme.mono; pointSize: Theme.size + 10; bold: true }
                    color: Theme.fg
                    text: panel.focus ? panel.whats.find(w => w[0] === panel.focus.what)[1].toLowerCase() + " by " + panel.focus.time
                        + ": " + panel.focus.want + "  (you had " + panel.focus.have + ")" : ""
                }
            }
        }

        Heading { name: "YOUR GAME VS YOUR TARGETS"; detail: "you / target, green from 90 %, yellow from 75 %" }
        // Minutes down, measures across.
        Grid {
            columns: 1 + panel.whats.length
            columnSpacing: 10; rowSpacing: 10
            Text { width: 90; text: "" }
            Repeater {
                model: panel.whats
                Text {
                    required property var modelData
                    width: 200; horizontalAlignment: Text.AlignHCenter
                    font { family: Theme.mono; pointSize: Theme.size }
                    color: modelData[2]; text: modelData[1]
                }
            }
            Repeater {
                model: panel.times.length * (1 + panel.whats.length)
                Item {
                    id: slot
                    required property int index
                    readonly property string time: panel.times[Math.floor(index / (1 + panel.whats.length))]
                    readonly property int col: index % (1 + panel.whats.length)
                    readonly property var c: col ? panel.cell(time, panel.whats[col - 1][0]) : null
                    width: col ? 200 : 90; height: 64
                    Text {
                        visible: slot.col === 0
                        anchors.verticalCenter: parent.verticalCenter
                        font { family: Theme.mono; pointSize: Theme.size + 4 }
                        color: Theme.muted; text: slot.time
                    }
                    Rectangle {
                        visible: slot.c !== null
                        anchors.fill: parent; radius: Theme.radius / 2
                        color: slot.c ? Qt.alpha(panel.gradeColor[slot.c.grade], 0.18) : "transparent"
                        border { width: 2; color: slot.c ? panel.gradeColor[slot.c.grade] : "transparent" }
                        Text {
                            anchors.centerIn: parent
                            textFormat: Text.StyledText
                            font { family: Theme.mono; pointSize: Theme.size + 8; bold: true }
                            color: slot.c ? panel.gradeColor[slot.c.grade] : Theme.fg
                            text: slot.c ? slot.c.have + "<font color='" + Theme.muted + "'> / " + slot.c.want + "</font>" : ""
                        }
                    }
                }
            }
        }

        Heading { name: "3:00 TO 8:00"; detail: "" }
        Row {
            spacing: 20
            Repeater {
                model: panel.report ? [["SUPPLY BLOCKED", panel.report.blocked.have + " s", panel.report.blocked.grade],
                    ["MONEY BANKED", "~" + panel.report.bank.have, panel.report.bank.grade]] : []
                Rectangle {
                    required property var modelData
                    width: 300; height: 96; radius: Theme.radius / 2
                    color: Qt.alpha(panel.gradeColor[modelData[2]], 0.18); border { width: 2; color: panel.gradeColor[modelData[2]] }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 8
                        font { family: Theme.mono; pointSize: Theme.size + 12; bold: true }
                        color: panel.gradeColor[parent.modelData[2]]; text: parent.modelData[1] }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 66
                        font { family: Theme.mono; pointSize: Theme.size - 1 }
                        color: Theme.muted; text: parent.modelData[0] }
                }
            }
        }
    }
}

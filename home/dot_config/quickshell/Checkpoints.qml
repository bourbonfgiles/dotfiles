import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II matchup's checkpoints (Sc2.qml), right beside the game
// window (over the right panel) while a game is on screen: one section per
// phase (opening to late game) with its goals and checkpoints. The current
// phase is lit with a bar beside it, past ones fade, then scroll away two minutes into the next; in it, done checkpoints
// fade and the next counts down. Dots: green workers, aqua scouting, yellow
// reads, purple tech.
PanelWindow {
    id: panel
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-sc2"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; right: true }
    margins { top: Theme.barZone + Theme.gapOuter; bottom: Theme.gapOuter; right: Theme.panelEdge }
    // From the game window's right edge, popout_gap away, to the screen edge:
    // the text sits next to the game, less head movement.
    implicitWidth: Sc2.window ? screen.width - Theme.panelEdge - Sc2.window.at[0] - Sc2.window.size[0] -
        (Theme.panelZone + Theme.gapOuter - Theme.panelWidth) : Theme.panelWidth
    color: Theme.solid
    mask: Region {}
    visible: Sc2.onScreen && Sc2.inGame && Sc2.checks.length > 0

    readonly property var checks: Sc2.checks
    readonly property var phases: Sc2.phases
    readonly property int next: { const i = checks.findIndex(c => c.t > Sc2.clock); return i < 0 ? checks.length : i }
    readonly property var colors: ({ eco: Theme.green, scout: Theme.aqua, read: Theme.yellow, tech: Theme.purple })

    // A phase's checkpoints, from its start to the next phase's, and where
    // they start in checks (QML hands the Repeater copies, so no indexOf).
    function within(i) {
        const from = phases[i].t, to = i + 1 < phases.length ? phases[i + 1].t : 1e9;
        return checks.filter(c => c.t >= from && c.t < to);
    }
    function offset(i) { const k = checks.findIndex(c => c.t >= phases[i].t); return k < 0 ? checks.length : k }
    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
    function line(c) {
        return c.then ? "<font color='" + Theme.yellow + "'>" + esc(c.text) + "</font>  " + Theme.glyph(0x2192) + " " + esc(c.then)
            : esc(c.text);
    }

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size + 1 }
        color: Theme.fg
        textFormat: Text.StyledText
        wrapMode: Text.WordWrap
    }

    Column {
        x: 28; y: 20; width: Theme.panelWidth - 56
        spacing: 8

        Item {
            width: parent.width; height: clock.height
            T { anchors.bottom: parent.bottom; color: Theme.blue; font.bold: true; text: Sc2.title }
            T { id: clock; anchors.right: parent.right; font.pointSize: Theme.size + 8; color: Theme.yellow; text: Sc2.time(Sc2.clock) }
        }

        Repeater {
            model: panel.phases
            Item {
                id: section
                required property var modelData
                required property int index
                readonly property bool current: index === Sc2.phaseIndex
                readonly property bool past: index < Sc2.phaseIndex
                // Two minutes into the next phase, a finished one scrolls away.
                readonly property bool gone: past && Sc2.clock >= panel.phases[index + 1].t + 120
                property real shift: gone ? col.height : 0
                Behavior on shift { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
                width: parent.width; height: col.height - shift
                visible: height > 0.5
                clip: shift > 0
                opacity: past ? 0.35 : current ? 1 : 0.7
                Behavior on opacity { NumberAnimation { duration: 400 } }

                Rectangle { visible: section.current; x: -14; width: 3; height: parent.height; radius: 2; color: Theme.accent }
                Column {
                    id: col
                    y: -section.shift
                    width: parent.width
                    spacing: 3
                    Heading { name: section.modelData.name.toUpperCase(); detail: "from " + Sc2.time(section.modelData.t) }
                    Repeater {
                        model: section.modelData.goals
                        T {
                            required property string modelData
                            width: parent.width
                            color: Theme.accent
                            text: Theme.glyph(0x203A) + " " + panel.esc(modelData)
                        }
                    }
                    Item { width: 1; height: 4 }
                    Repeater {
                        model: panel.within(section.index)
                        Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property int at: panel.offset(section.index) + index
                            readonly property bool done: at < panel.next
                            readonly property bool isNext: at === panel.next
                            readonly property bool justNow: done && Sc2.clock - modelData.t < 20
                            width: parent.width; height: text.height + 4
                            radius: Theme.radius / 2
                            color: justNow ? Theme.overlay : isNext ? Theme.surface : "transparent"
                            opacity: section.current && done && !justNow ? 0.45 : 1

                            T { x: 6; y: 2; color: Theme.muted; text: row.modelData.time }
                            T { x: 64; y: 2; color: panel.colors[row.modelData.kind]; text: Theme.glyph(0x25CF) }
                            T {
                                id: text
                                x: 88; y: 2; width: parent.width - x - (row.isNext ? 66 : 6)
                                text: panel.line(row.modelData)
                            }
                            T {
                                visible: row.isNext
                                anchors.right: parent.right; anchors.rightMargin: 6; y: 2
                                color: Theme.accent
                                text: "in " + Math.ceil(row.modelData.t - Sc2.clock) + "s"
                            }
                        }
                    }
                }
            }
        }
    }
}

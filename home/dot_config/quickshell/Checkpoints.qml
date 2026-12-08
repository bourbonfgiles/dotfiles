import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II matchup's checkpoints (Sc2.qml), right beside the game
// window (over the right panel) while a game is on screen: worker targets,
// scouting, reads ("if you see this | do that") and tech, by game time. Done
// ones fade, the next counts down; a macro reminder at the top changes every 20 s.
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
    readonly property int next: { const i = checks.findIndex(c => c.t > Sc2.clock); return i < 0 ? checks.length : i }
    readonly property int first: Math.max(0, next - 4)
    readonly property var kinds: ({
        eco: { label: "ECO", color: Theme.green },
        scout: { label: "SCOUT", color: Theme.aqua },
        read: { label: "READ", color: Theme.yellow },
        tech: { label: "TECH", color: Theme.purple }
    })

    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
    function col(c, s) { return "<font color='" + c + "'>" + s + "</font>" }

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size + 2 }
        color: Theme.fg
        textFormat: Text.PlainText
    }

    Column {
        x: 28; y: 28; width: Theme.panelWidth - 56

        Item {
            width: parent.width; height: heading.height
            Heading { id: heading; width: parent.width - clock.width - 16; name: "CHECKPOINTS"; detail: Sc2.title }
            T { id: clock; anchors.right: parent.right; y: 12; color: Theme.yellow; text: Sc2.time(Sc2.clock) }
        }

        // Macro reminders: one lit at a time, changing every 20 s.
        Repeater {
            model: Sc2.always
            T {
                required property string modelData
                required property int index
                readonly property bool lit: index === Math.floor(Sc2.clock / 20) % Sc2.always.length
                width: parent.width; wrapMode: Text.WordWrap
                topPadding: 3; bottomPadding: 3
                color: lit ? Theme.accent : Theme.muted
                font.bold: lit
                text: modelData
            }
        }
        Item { width: 1; height: 14 }

        Repeater {
            model: panel.checks.slice(panel.first)
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property int at: panel.first + index
                readonly property bool done: at < panel.next
                readonly property bool isNext: at === panel.next
                readonly property bool justNow: done && Sc2.clock - modelData.t < 15
                readonly property var kind: panel.kinds[modelData.kind]
                width: parent.width; height: line.height + 10
                radius: Theme.radius / 2
                color: justNow ? Theme.overlay : isNext ? Theme.surface : "transparent"
                // A read stays worth a glance after its time; the rest fade.
                opacity: done && !justNow ? (modelData.kind === "read" ? 0.65 : 0.35) : 1
                Behavior on opacity { NumberAnimation { duration: 300 } }

                T { x: 8; y: 5; color: Theme.muted; text: modelData.time }
                T { x: 72; y: 5; font.pointSize: Theme.size - 1; font.bold: true; color: row.kind.color; text: row.kind.label }
                T {
                    id: line
                    x: 140; y: 5; width: parent.width - x - (row.isNext ? 70 : 8)
                    wrapMode: Text.WordWrap
                    textFormat: Text.StyledText
                    text: row.modelData.then
                        ? panel.col(Theme.yellow, panel.esc(row.modelData.text)) + "  " + Theme.glyph(0x2192) + " " + panel.esc(row.modelData.then)
                        : panel.esc(row.modelData.text)
                }
                T {
                    visible: row.isNext
                    anchors { right: parent.right; rightMargin: 8 }
                    y: 5
                    color: Theme.accent
                    text: "in " + Math.ceil(row.modelData.t - Sc2.clock) + "s"
                }
            }
        }
    }
}

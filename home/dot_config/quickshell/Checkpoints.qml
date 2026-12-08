import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II matchup's checkpoints (Sc2.qml), right beside the game
// window (over the right panel) while a game is on screen, kept quiet: the
// clock, the phase's goals, what just came due, and the next two. Dots:
// green workers, aqua scouting, yellow reads, purple tech.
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

    // Only what matters now: what just came due (25 s), and the next two.
    readonly property var checks: Sc2.checks
    readonly property int next: { const i = checks.findIndex(c => c.t > Sc2.clock); return i < 0 ? checks.length : i }
    readonly property var now: checks.slice(0, next).filter(c => Sc2.clock - c.t < 25)
    readonly property var upcoming: checks.slice(next, next + 2)
    readonly property var colors: ({ eco: Theme.green, scout: Theme.aqua, read: Theme.yellow, tech: Theme.purple })

    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
    function line(c) {
        const dot = "<font color='" + colors[c.kind] + "'>" + Theme.glyph(0x25CF) + "</font>  ";
        return dot + (c.then ? "<font color='" + Theme.yellow + "'>" + esc(c.text) + "</font>  " + Theme.glyph(0x2192) + " " + esc(c.then)
            : esc(c.text));
    }

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size + 2 }
        color: Theme.fg
        textFormat: Text.StyledText
        wrapMode: Text.WordWrap
    }

    Column {
        x: 28; y: 28; width: Theme.panelWidth - 56
        spacing: 6

        Item {
            width: parent.width; height: clock.height
            T { anchors.bottom: parent.bottom; color: Theme.blue; text: Sc2.title + (Sc2.phase ? "  " + Sc2.phase.name : "") }
            T { id: clock; anchors.right: parent.right; font.pointSize: Theme.size + 8; color: Theme.yellow; text: Sc2.time(Sc2.clock) }
        }
        // The phase's overall goals.
        Repeater {
            model: Sc2.phase ? Sc2.phase.goals : []
            T {
                required property string modelData
                width: parent.width
                color: Theme.accent
                text: Theme.glyph(0x203A) + " " + panel.esc(modelData)
            }
        }

        Item { width: 1; height: 18 }
        Repeater {
            model: panel.now
            Rectangle {
                required property var modelData
                width: parent.width; height: big.height + 20
                radius: Theme.radius / 2
                color: Theme.surface
                T { id: big; x: 14; y: 10; width: parent.width - 28; font.pointSize: Theme.size + 5; text: panel.line(modelData) }
            }
        }

        Item { width: 1; height: 12 }
        Repeater {
            model: panel.upcoming
            Item {
                required property var modelData
                required property int index
                width: parent.width; height: row.height + 8
                T { id: row; x: 14; width: parent.width - 120; color: Theme.fg; text: panel.line(modelData) }
                T {
                    anchors.right: parent.right; anchors.rightMargin: 14
                    color: Theme.muted
                    text: index === 0 ? "in " + Math.ceil(modelData.t - Sc2.clock) + "s" : modelData.time
                }
            }
        }
    }
}

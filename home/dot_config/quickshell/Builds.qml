import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II build order (Sc2.qml), right beside the game window (over
// the right panel) while a game is on screen: done steps fade, the next counts down, scouting reminders in aqua,
// the build's supply and worker goal to keep pace with, the answer to the last
// question (Alt+X opens the box, Ask.qml), and
// the build's Adapt notes below.
PanelWindow {
    id: panel
    // Bottom: over the right panel (Background) but under windows, so the
    // ask box (Ask.qml) shows on top of it.
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell-builds"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; right: true }
    margins { top: Theme.barZone + Theme.gapOuter; bottom: Theme.gapOuter; right: Theme.panelEdge }
    // From the game window's right edge, popout_gap away, to the screen edge:
    // the text sits next to the game, less head movement.
    implicitWidth: Sc2.window ? screen.width - Theme.panelEdge - Sc2.window.at[0] - Sc2.window.size[0] -
        (Theme.panelZone + Theme.gapOuter - Theme.panelWidth) : Theme.panelWidth
    color: Theme.solid
    mask: Region {}
    visible: Sc2.onScreen && Sc2.inGame && Sc2.build !== null

    readonly property var b: Sc2.build
    readonly property var steps: b ? b.steps : []
    // The first step still to come; the last ones done stay in view.
    readonly property int next: Sc2.current
    readonly property int first: Math.max(0, next - 3)

    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
    function col(c, s) { return "<font color='" + c + "'>" + s + "</font>" }

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size + 2 }
        color: Theme.fg
        textFormat: Text.PlainText
    }

    Column {
        x: 28; y: 28; width: Theme.panelWidth - 56
        spacing: 0

        Heading {
            name: "BUILD"
            detail: Sc2.matchup.toUpperCase().replace("V", "v") + "  " + (Sc2.pick + 1) + "/" + Sc2.choices.length + "  " +
                (panel.b ? panel.b.type : "") + "  ask " + (Sc2.askOn ? "on" : "off") +
                (Sc2.cursor < 0 ? "  clock" : "  my pace")
        }
        Item {
            width: parent.width; height: title.height + 6
            T { id: title; width: parent.width - clock.width - 16; elide: Text.ElideRight; color: Theme.bright; text: panel.b ? panel.b.name : "" }
            T { id: clock; anchors.right: parent.right; color: Theme.yellow; text: Sc2.time(Sc2.clock) }
        }
        T {
            width: parent.width; elide: Text.ElideRight
            font.pointSize: Theme.size - 1; color: Theme.muted
            text: panel.b ? panel.b.source : ""
        }
        Item { width: 1; height: 10 }
        // Keep pace: the build's supply now, and its next worker goal.
        T {
            width: parent.width; elide: Text.ElideRight
            textFormat: Text.StyledText
            text: "Supply " + panel.col(Theme.yellow, Sc2.pace) + " now" + (Sc2.workers ? "&nbsp;&nbsp;&nbsp;Workers " +
                panel.col(Theme.yellow, Sc2.workers.n) + " by " + Sc2.workers.time +
                (Sc2.workers.note ? "  " + panel.col(Theme.muted, panel.esc(Sc2.workers.note)) : "") : "")
        }
        T { visible: Sc2.notice !== ""; color: Theme.accent; text: Sc2.notice }

        // ── Asking ──────────────────────────────────────────────────────────
        // Always in view; while you type, Ask.qml's window covers it exactly
        // (hyprland.lua's sc2-ask rule). The pointer can't reach it: SC2
        // confines it, for edge panning.
        Item { width: 1; height: 8 }
        Rectangle {
            visible: Sc2.askOn
            width: 560; height: 40
            color: "transparent"
            border.color: Theme.overlay
            radius: Theme.radius / 2
            T {
                anchors { fill: parent; leftMargin: 12 }
                verticalAlignment: Text.AlignVCenter
                color: Theme.muted
                text: "Alt+X  ask, or switch build"
            }
        }
        Column {
            visible: Sc2.answer !== null
            width: parent.width
            topPadding: 10
            spacing: 4
            T {
                width: parent.width; elide: Text.ElideRight
                font.pointSize: Theme.size; color: Theme.muted
                text: Sc2.answer ? Sc2.answer.at + "  " + Sc2.answer.q + (Sc2.answer.mine ? " / " + Sc2.answer.mine : "") +
                    "  " + (Sc2.answer.thinking ? "asking Claude…" : Sc2.answer.from) : ""
            }
            Repeater {
                model: Sc2.answer ? Sc2.answer.lines : []
                T {
                    required property var modelData
                    width: parent.width; wrapMode: Text.WordWrap
                    textFormat: Text.StyledText
                    text: panel.col(modelData.label === "Error" ? Theme.red : Theme.blue, panel.esc(modelData.label)) + "  " + panel.esc(modelData.text)
                }
            }
        }
        Item { width: 1; height: 14 }

        Repeater {
            model: panel.steps.slice(panel.first, panel.first + (Sc2.answer ? 14 : 18))
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property int at: panel.first + index
                readonly property bool done: at < panel.next
                readonly property bool isNext: at === panel.next
                readonly property bool justNow: done && Sc2.clock - modelData.t < 4
                readonly property color tint: modelData.scout ? Theme.aqua : Theme.fg
                width: parent.width; height: line.height + 10
                radius: Theme.radius / 2
                color: justNow ? Theme.overlay : isNext ? Theme.surface : "transparent"
                opacity: done && !justNow ? 0.4 : 1
                Behavior on opacity { NumberAnimation { duration: 300 } }

                T { x: 8; y: 5; color: Theme.muted; text: modelData.time }
                T { x: 72; y: 5; color: Theme.yellow; text: modelData.scout ? Theme.glyph(0xF0208) : modelData.supply }
                T {
                    id: line
                    x: 116; y: 5; width: parent.width - x - (isNext ? 70 : 8); wrapMode: Text.WordWrap
                    textFormat: Text.StyledText
                    color: row.tint
                    text: panel.esc(modelData.action) +
                        (modelData.note ? "  <font color='" + Theme.muted + "'>" + panel.esc(modelData.note) + "</font>" : "")
                }
                T {
                    visible: row.isNext
                    anchors { right: parent.right; rightMargin: 8 }
                    y: 5
                    readonly property int secs: Math.ceil(row.modelData.t - Sc2.clock)
                    color: secs < 0 ? Theme.red : Theme.accent
                    text: secs < 0 ? -secs + "s behind" : "in " + secs + "s"
                }
            }
        }

        Heading { name: "ADAPT"; visible: panel.b !== null && panel.b.adapt.length > 0 }
        Repeater {
            model: panel.b ? panel.b.adapt : []
            T {
                required property var modelData
                width: parent.width; wrapMode: Text.WordWrap
                bottomPadding: 6
                font.pointSize: Theme.size
                textFormat: Text.StyledText
                text: "<font color='" + Theme.yellow + "'>" + panel.esc(modelData.when) + "</font> " + Theme.glyph(0x2192) + " " + panel.esc(modelData.then)
            }
        }
    }
}

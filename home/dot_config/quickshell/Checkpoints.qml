import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II matchup's checkpoints (Sc2.qml), right beside the game
// window (over the right panel) while a game is on screen: the build's tech
// path as icon cards, then the current phase and the next in two
// columns, each with its checkpoints. The current phase is lit with a bar beside it;
// past ones fade. Each row's icon
// is the building or unit it names (Sc2Icon.qml), coloured by kind: green
// workers, aqua scouting, yellow reads, purple tech.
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
    // A row's icon: the first building or unit its text names, else its kind.
    readonly property var words: [
        [/\bhatch/i, "hatch"], [/\bpool\b/i, "pool"], [/ling speed|roach speed/i, "speed"],
        [/\bqueens?\b/i, "queen"], [/roach warren|\broach(es)?\b/i, "roach"], [/ravager/i, "ravager"],
        [/\blair\b/i, "lair"], [/\bhive\b/i, "hive"], [/\bspire\b/i, "spire"], [/hydra/i, "hydra"],
        [/\bevo\b|\+\d/i, "evo"], [/\bspores?\b/i, "spore"], [/\bgas\b/i, "gas"],
        [/pylon/i, "pylon"], [/nexus/i, "nexus"], [/stargate|phoenix|void ray/i, "stargate"],
        [/twilight|charge/i, "twilight"], [/blink/i, "blink"], [/forge/i, "forge"], [/robo|immortal|colossus/i, "robo"],
        [/oracle/i, "oracle"], [/cannon/i, "cannon"], [/\bgates?\b|gateway|adept|stalker/i, "gateway"], [/\bcore\b/i, "core"],
        [/mutas?\b/i, "muta"], [/\bbanes?\b|baneling/i, "bane"], [/swarm host/i, "swarmhost"], [/ultra/i, "ultra"],
        [/barracks/i, "barracks"], [/factor(y|ies)/i, "factory"], [/starport/i, "starport"], [/armory/i, "armory"],
        [/fusion core/i, "fusion"], [/\btanks?\b/i, "tank"], [/\bthors?\b/i, "thor"], [/hellion/i, "hellion"],
        [/widow mine|\bmines\b/i, "mine"], [/banshee/i, "banshee"], [/liberator/i, "liberator"],
        [/battlecruiser|\bBCs?\b/, "bc"], [/marine|\bbio\b/i, "marine"], [/medivac/i, "medivac"], [/cyclone/i, "cyclone"],
        [/ghost/i, "ghost"], [/reaper/i, "reaper"], [/\bCCs?\b/, "cc"], [/overseer/i, "overseer"], [/corruptor/i, "corruptor"],
        [/viper/i, "viper"], [/\blings?\b/i, "ling"], [/sentr(y|ies)/i, "sentry"], [/\bdrones?\b|\bprobes?\b/i, "drone"]]
    function iconFor(c) {
        if (c.kind === "eco" || c.kind === "scout") return c.kind;
        let best = null, at = 1e9;
        for (const [re, name] of words) {
            const i = c.text.search(re);
            if (i >= 0 && i < at) { at = i; best = name }
        }
        return best || c.kind;
    }
    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
    function line(c) {
        return c.then ? "<font color='" + Theme.yellow + "'>" + esc(c.text) + "</font>  " + Theme.glyph(0x2192) + " " + esc(c.then)
            : esc(c.text);
    }

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size + 3 }
        color: Theme.fg
        textFormat: Text.StyledText
        wrapMode: Text.WordWrap
    }

    Column {
        x: 28; y: 20; width: panel.width - 56
        spacing: 8

        Item {
            width: parent.width; height: clock.height
            T { anchors.bottom: parent.bottom; color: Theme.blue; font.bold: true; text: Sc2.title }
            T { id: clock; anchors.right: parent.right; font.pointSize: Theme.size + 8; color: Theme.yellow; text: Sc2.time(Sc2.clock) }
        }

        // The build's tech path: done steps ticked, the next one lit.
        Row {
            id: route
            visible: Sc2.route.length > 0
            readonly property int next: { const i = Sc2.route.findIndex(r => r.t > Sc2.clock); return i < 0 ? Sc2.route.length : i }
            readonly property real arrow: 14
            readonly property real card: (parent.width - arrow * (Sc2.route.length - 1)) / Math.max(1, Sc2.route.length)
            Repeater {
                model: Sc2.route
                Row {
                    id: step
                    required property var modelData
                    required property int index
                    readonly property bool done: index < route.next
                    readonly property bool isNext: index === route.next
                    T {
                        visible: step.index > 0
                        width: route.arrow; height: box.height
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        color: Theme.muted; text: Theme.glyph(0x203A)
                    }
                    Rectangle {
                        id: box
                        width: route.card; height: 92
                        radius: Theme.radius / 2
                        color: step.isNext ? Theme.surface : "transparent"
                        border { width: 1; color: step.isNext ? Theme.accent : Theme.overlay }
                        opacity: step.done ? 0.45 : 1
                        Sc2Icon {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 8
                            size: 44
                            name: step.modelData.icon
                            color: step.isNext ? Theme.accent : Theme.fg
                        }
                        Sc2Icon {
                            visible: step.done
                            anchors { right: parent.right; top: parent.top; margins: 3 }
                            size: 12; name: "done"; color: Theme.green
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 54
                            font { family: Theme.mono; pointSize: Theme.size - 2 }
                            color: Theme.fg; text: step.modelData.label
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 70
                            font { family: Theme.mono; pointSize: Theme.size - 2 }
                            color: step.isNext ? Theme.accent : Theme.muted
                            text: step.isNext ? "in " + Math.ceil(step.modelData.t - Sc2.clock) + "s" : step.modelData.time
                        }
                    }
                }
            }
        }

        // Two cards, read left to right: the current phase, then the next. At each
        // phase change the next card slides left and the one after appears on the right.
        Row {
            width: parent.width
            spacing: 40
            Repeater {
                model: 2
                Column {
                    id: side
                    required property int index
                    readonly property int half: Math.ceil(panel.phases.length / 2)
                    readonly property int now: Math.max(0, Sc2.phaseIndex)
                    readonly property var phases: panel.phases.map((p, i) => i).filter(i => i === now + index)
                    width: (parent.width - parent.spacing) / 2
                    spacing: 8
                Repeater {
                    model: side.phases
                    Item {
                        id: section
                        required property int modelData       // the phase's index
                        readonly property int phaseAt: modelData
                        readonly property var phase: panel.phases[modelData]
                        readonly property bool current: phaseAt === Sc2.phaseIndex
                        readonly property bool past: phaseAt < Sc2.phaseIndex
                        width: parent.width; height: col.height
                        opacity: past ? 0.35 : current ? 1 : 0.7
                        Behavior on opacity { NumberAnimation { duration: 400 } }

                        Rectangle { visible: section.current; x: -14; width: 3; height: parent.height; radius: 2; color: Theme.accent }
                        Column {
                            id: col
                            width: parent.width
                            spacing: 3
                            Heading { name: section.phase.name.toUpperCase(); detail: "from " + Sc2.time(section.phase.t) }
                            Repeater {
                                model: panel.within(section.phaseAt)
                                Rectangle {
                                    id: row
                                    required property var modelData
                                    required property int index
                                    readonly property int at: panel.offset(section.phaseAt) + index
                                    readonly property bool done: at < panel.next
                                    readonly property bool isNext: at === panel.next
                                    readonly property bool justNow: done && Sc2.clock - modelData.t < 20
                                    width: parent.width; height: Math.max(text.height, 40) + 8 + forks.height
                                    radius: Theme.radius / 2
                                    color: justNow ? Theme.overlay : isNext ? Theme.surface : "transparent"
                                    opacity: section.current && done && !justNow ? 0.45 : 1

                                    T { x: 6; y: 9; color: Theme.muted; text: row.modelData.time }
                                    Sc2Icon { x: 80; y: 4; size: 40; name: panel.iconFor(row.modelData); color: panel.colors[row.modelData.kind] }
                                    T {
                                        id: text
                                        x: 132; y: 9; width: parent.width - x - (row.isNext ? 80 : 6)
                                        text: panel.line(row.modelData)
                                    }
                                    T {
                                        visible: row.isNext
                                        anchors.right: parent.right; anchors.rightMargin: 6; y: 9
                                        color: Theme.accent
                                        text: "in " + Math.ceil(row.modelData.t - Sc2.clock) + "s"
                                    }
                                    // What the scout can find, in icons: their tech (captioned),
                                    // "?" over the units it makes, then your answer.
                                    Grid {
                                        id: forks
                                        x: 132; y: Math.max(text.height, 40) + 10
                                        width: parent.width - x - 8
                                        columns: 1; columnSpacing: 10; rowSpacing: 8
                                        bottomPadding: children.length > 1 ? 8 : 0
                                        Repeater {
                                            // Folded away 90 s after the scout.
                                            // A scout's forks show from 30 s before it to 60 s after, so two never stack.
                                            model: Sc2.clock < row.modelData.t - 30 || Sc2.clock - row.modelData.t > 60 ? [] : row.modelData.branches
                                            Item {
                                                id: fork
                                                required property var modelData
                                                required property int index
                                                width: forks.width; height: 84
                                                Rectangle { anchors.fill: parent; radius: Theme.radius / 2; color: "transparent"; border { width: 1; color: Theme.overlay } }
                                                Item {
                                                    x: 6; width: 120; height: parent.height
                                                    Sc2Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 4; size: 52; name: fork.modelData.icon; color: Theme.yellow }
                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter; y: 59
                                                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                                        font { family: Theme.mono; pointSize: Theme.size - 2 }
                                                        color: Theme.yellow; text: fork.modelData.label
                                                    }
                                                }
                                                Row {
                                                    x: 134; y: 22; spacing: 6
                                                    T { visible: fork.modelData.maybe.length > 0; y: 2; color: Theme.muted; text: "?" }
                                                    Repeater {
                                                        model: fork.modelData.maybe
                                                        Sc2Icon { required property string modelData; size: 36; name: modelData; color: Theme.muted; faded: true }
                                                    }
                                                }
                                                Row {
                                                    x: parent.width - width - 8; y: 2; spacing: 2
                                                    T { y: 18; color: Theme.muted; text: Theme.glyph(0x2192) }
                                                    Repeater {
                                                        model: fork.modelData.answer
                                                        Item {
                                                            id: pick
                                                            required property string modelData
                                                            readonly property bool or: modelData === "or"
                                                            width: or ? 30 : 80; height: 80
                                                            T { visible: pick.or; anchors.centerIn: parent; anchors.verticalCenterOffset: -10; color: Theme.muted; text: "or" }
                                                            Sc2Icon { id: answer; visible: !pick.or; anchors.horizontalCenter: parent.horizontalCenter; size: 54; name: pick.modelData; color: Theme.green }
                                                            Text {
                                                                visible: !pick.or
                                                                anchors.horizontalCenter: parent.horizontalCenter; y: 59
                                                                font { family: Theme.mono; pointSize: Theme.size - 2 }
                                                                color: Theme.green; text: answer.label
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                    // NOW, under the current phase: read in a glance. The next pro
                    // targets as big numbers, and the buildings to scout for (30 s ahead).
                    Column {
                        id: glance
                        readonly property var target: Sc2.macro.find(m => m.t >= Sc2.clock) || Sc2.macro[Sc2.macro.length - 1] || null
                        readonly property var look: Sc2.looks.filter(l => l.t <= Sc2.clock + 30).pop() || Sc2.looks[0] || null
                        visible: side.index === 0 && (target !== null || look !== null)
                        width: parent.width
                        spacing: 6
                        topPadding: 10
                        Heading { name: "NOW"; detail: glance.target ? "pro targets by " + glance.target.time : "" }
                        Row {
                            visible: glance.target !== null
                            spacing: 10
                            Repeater {
                                model: glance.target ? [["DRONES", glance.target.drones], ["QUEENS", glance.target.queens], ["BASES", glance.target.bases]].filter(x => x[1] !== undefined) : []
                                Rectangle {
                                    required property var modelData
                                    width: 130; height: 74; radius: Theme.radius / 2
                                    color: "transparent"; border { width: 1; color: Theme.overlay }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 2; font { family: Theme.mono; pointSize: Theme.size + 14; bold: true } color: Theme.green; text: parent.modelData[1] }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 52; font { family: Theme.mono; pointSize: Theme.size - 2 } color: Theme.muted; text: parent.modelData[0] }
                                }
                            }
                        }
                        T { visible: glance.look !== null; topPadding: 4; color: Theme.aqua; text: "SCOUT FOR" }
                        Row {
                            spacing: 14
                            Repeater {
                                model: glance.look ? glance.look.icons : []
                                Column {
                                    id: seek
                                    required property string modelData
                                    spacing: 2
                                    Sc2Icon { id: seekIcon; anchors.horizontalCenter: parent.horizontalCenter; size: 60; name: seek.modelData; color: Theme.aqua }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; font { family: Theme.mono; pointSize: Theme.size - 1 } color: Theme.aqua; text: seekIcon.label }
                                }
                            }
                        }
                    }

                    // Counters, always on: their units, your answers, and what not to build.
                    // Single units (cheese, early pressure) until mid game, then whole armies.
                    // They sit under the next phase (alone, in the last), away from the current one's forks.
                    Column {
                        id: chart
                        readonly property bool armies: Sc2.phaseIndex >= side.half
                        readonly property var rows: Sc2.counters.filter(c => c.army === armies)
                        visible: side.index === 1 && rows.length > 0
                        width: parent.width
                        spacing: 4
                        topPadding: 6
                        Heading { name: chart.armies ? "ARMIES" : "COUNTERS"; detail: chart.armies ? "their army: build, or don't" : "their units: build, or don't" }
                        Repeater {
                            model: chart.rows
                            Item {
                                id: counter
                                required property var modelData
                                width: parent.width; height: 50
                                Rectangle { anchors.fill: parent; radius: Theme.radius / 2; color: "transparent"; border { width: 1; color: Theme.overlay } }
                                Row {
                                    x: 8; y: 2; spacing: 4
                                    T { visible: counter.modelData.name !== ""; y: 10; width: 120; elide: Text.ElideRight; color: Theme.yellow; text: counter.modelData.name }
                                    Repeater {
                                        model: counter.modelData.them
                                        Sc2Icon { required property string modelData; size: 44; name: modelData; color: Theme.yellow }
                                    }
                                    T { y: 10; width: 30; horizontalAlignment: Text.AlignHCenter; color: Theme.muted; text: Theme.glyph(0x2192) }
                                    Repeater {
                                        model: counter.modelData.good
                                        Sc2Icon { required property string modelData; size: 44; name: modelData; color: Theme.green }
                                    }
                                }
                                Row {
                                    anchors.right: parent.right; anchors.rightMargin: 8; y: 2; spacing: 4
                                    visible: counter.modelData.bad.length > 0
                                    T { y: 10; color: Theme.red; text: "not" }
                                    Repeater {
                                        model: counter.modelData.bad
                                        Item {
                                            required property string modelData
                                            width: 44; height: 44
                                            Sc2Icon { anchors.fill: parent; size: 44; name: parent.modelData; color: Theme.red }
                                            T { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -4; color: Theme.red; font.pointSize: Theme.size + 2; font.bold: true; text: Theme.glyph(0x2715) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II matchup's checkpoints (Sc2.qml), right beside the game
// window (over the right panel) while a game is on screen: the build's tech
// path as icon cards, then the current phase and the next in two
// columns, each with its checkpoints. The current phase is lit with a bar beside it;
// past ones fade. Each row's icon
// is the building or unit it names (Sc2Icon.qml); its stripe and time are
// coloured by what it is about: green macro, orange army, purple buildings,
// aqua scouting, yellow reads.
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
    // Each row's colour says what it is about: macro, army, buildings, scouting or a read.
    readonly property var colors: ({ macro: Theme.green, army: Theme.orange, building: Theme.purple, scout: Theme.aqua, read: Theme.yellow })
    readonly property var groups: [["macro", "Macro"], ["army", "Army"], ["building", "Buildings"], ["scout", "Scout"], ["read", "Read"]]
    readonly property var macroIcons: ["hatch", "queen", "drone", "gas", "overlord"]
    readonly property var armyIcons: ["ling", "roach", "ravager", "hydra", "bane", "muta", "lurker", "ultra", "corruptor",
        "viper", "swarmhost", "broodlord", "infestor", "overseer"]
    readonly property var buildingWords: /warren|nest|\bden\b|\bpit\b|spire|\bevos?\b|\blair\b|\bhive\b|spores?\b|spines?\b|cavern|speed|\+\d/i
    // A sound as a scout, a read or an army row comes due, so your eyes can stay on the game.
    readonly property var chimes: ({ scout: "message-new-instant", read: "dialog-warning", army: "bell" })
    property real heard: 0
    Connections {
        target: Sc2
        function onClockChanged() {
            const now = Sc2.clock;
            if (now < panel.heard) panel.heard = now;
            const due = Sc2.checks.filter(c => c.t > panel.heard && c.t <= now && now - c.t < 2);
            panel.heard = now;
            const sound = due.map(c => panel.chimes[panel.group(c)]).find(Boolean);
            if (sound && Sc2.inGame && Sc2.ticking)
                Quickshell.execDetached(["pw-play", `/usr/share/sounds/freedesktop/stereo/${sound}.oga`]);
        }
    }
    function group(c) {
        if (c.kind === "eco") return "macro";
        if (c.kind !== "tech") return c.kind;
        if (buildingWords.test(c.text)) return "building";
        const i = iconFor(c);
        return macroIcons.includes(i) ? "macro" : armyIcons.includes(i) ? "army" : "building";
    }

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
        [/mutas?\b/i, "muta"], [/bane nest|bane speed/i, "banenest"], [/\bbanes?\b|baneling/i, "bane"], [/swarm host/i, "swarmhost"], [/ultra/i, "ultra"],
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
            T { id: title; anchors.bottom: parent.bottom; color: Theme.blue; font.bold: true; text: Sc2.title }
            // The row colours' key.
            Row {
                anchors.left: title.right; anchors.leftMargin: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                spacing: 16
                Repeater {
                    model: panel.groups
                    Row {
                        required property var modelData
                        spacing: 6
                        Rectangle { y: 4; width: 14; height: 14; radius: 3; color: panel.colors[parent.modelData[0]] }
                        Text { font { family: Theme.mono; pointSize: Theme.size - 1 } color: panel.colors[parent.modelData[0]]; text: parent.modelData[1] }
                    }
                }
            }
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
                        Rectangle {
                            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 1
                            width: parent.width - 16; height: 3; radius: 2
                            color: panel.colors[panel.group({ kind: "tech", text: step.modelData.label })]
                        }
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
                        // The line between the two columns.
                        Rectangle { visible: side.index === 1; x: -22; width: 2; height: parent.height; color: Theme.overlay }
                        Column {
                            id: col
                            width: parent.width
                            spacing: 5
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
                                    color: Qt.alpha(tint, isNext || justNow ? 0.28 : panel.group(modelData) === "army" ? 0.2 : 0.1)
                                    opacity: section.current && done && !justNow ? 0.45 : 1

                                    readonly property color tint: panel.colors[panel.group(modelData)]
                                    Rectangle { x: 0; y: 0; width: 6; height: parent.height; radius: 2; color: row.tint }
                                    T { x: 14; y: 9; color: row.tint; font.bold: true; text: row.modelData.time }
                                    Sc2Icon { x: 80; y: 4; size: 40; name: panel.iconFor(row.modelData); color: row.tint }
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
                        // This session's focus, from the last game's report (Sc2Report.qml).
                        Text {
                            visible: Sc2.focus !== ""
                            font { family: Theme.mono; pointSize: Theme.size + 6; bold: true }
                            color: Theme.orange; text: "FOCUS: " + Sc2.focus
                        }
                        Row {
                            visible: glance.target !== null
                            spacing: 10
                            Repeater {
                                model: glance.target ? [["DRONES", glance.target.drones, Theme.green], ["ARMY SUPPLY", glance.target.army, Theme.orange],
                                    ["QUEENS", glance.target.queens, Theme.green], ["BASES", glance.target.bases, Theme.green]].filter(x => x[1] !== undefined) : []
                                Rectangle {
                                    required property var modelData
                                    width: 130; height: 74; radius: Theme.radius / 2
                                    color: Qt.alpha(modelData[2], 0.12); border { width: 2; color: Qt.alpha(modelData[2], 0.6) }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 2; font { family: Theme.mono; pointSize: Theme.size + 14; bold: true } color: parent.modelData[2]; text: parent.modelData[1] }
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
                }
            }
        }
    }
}

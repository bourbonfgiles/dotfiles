import Quickshell
import Quickshell.Wayland
import QtQuick

// The StarCraft II matchup's plan (Sc2.qml), right beside the game window
// while a game is on screen, all as cards to read at a glance: the build's
// tech path, then the next steps to do (icon, a word or two, and the supply
// or time), then what to do if you see their tech, then NOW (targets, what to
// scout for) fixed at the bottom. Colours: green macro, orange army, purple
// buildings, aqua scouting, yellow if you see. Nothing is greyed out: done
// steps leave.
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
    visible: Sc2.onScreen && Sc2.inGame && (Sc2.dos.length > 0 || Sc2.checks.length > 0)

    // Each card's colour says what it is about: macro, army, buildings, scouting or a read.
    readonly property var colors: ({ macro: Theme.green, army: Theme.orange, building: Theme.purple, scout: Theme.aqua, read: Theme.yellow })
    readonly property var groups: [["macro", "Macro"], ["army", "Army"], ["building", "Buildings"], ["scout", "Scout"], ["read", "If you see"]]
    readonly property var macroIcons: ["hatch", "queen", "drone", "gas", "overlord", "eco"]
    readonly property var armyIcons: ["ling", "roach", "ravager", "hydra", "bane", "muta", "lurker", "ultra", "corruptor",
        "viper", "swarmhost", "broodlord", "overseer"]
    readonly property var buildingWords: /warren|nest|\bden\b|\bpit\b|spire|\bevos?\b|\blair\b|\bhive\b|spores?\b|spines?\b|cavern|speed|\+\d/i
    function groupOf(icon, label) {
        if (icon === "scout") return "scout";
        if (buildingWords.test(label)) return "building";
        return macroIcons.includes(icon) ? "macro" : armyIcons.includes(icon) ? "army" : "building";
    }

    // What to do and what to look out for. A plan in the older format (rows of
    // text) shows its rows as cards: builds and scouts to do, reads to look out for.
    readonly property var dos: Sc2.dos.length ? Sc2.dos : Sc2.checks.filter(c => c.kind !== "read")
        .map(c => ({ t: c.t, time: c.time, supply: 0, icon: iconFor(c), label: c.text }))
    readonly property var ifs: Sc2.dos.length ? Sc2.ifs : Sc2.checks.filter(c => c.kind === "read")
        .map(c => ({ t: c.t, time: c.time, icon: iconFor(c), what: c.text, then: c.then }))
    readonly property int next: { const i = dos.findIndex(d => d.t > Sc2.clock); return i < 0 ? dos.length : i }
    // The next 16 steps; a step just done stays 8 s, ticked.
    readonly property var upcoming: dos.filter(d => d.t > Sc2.clock - 8).slice(0, 16)
    // Reads from 45 s before they're likely to 2 minutes after: you'll see them late.
    readonly property var watching: ifs.filter(r => Sc2.clock >= r.t - 45 && Sc2.clock <= r.t + 120).slice(-4)

    // A sound as a scout, army step or read comes due, so your eyes can stay on the game.
    readonly property var chimes: ({ scout: "message-new-instant", read: "dialog-warning", army: "bell" })
    property real heard: 0
    Connections {
        target: Sc2
        function onClockChanged() {
            const now = Sc2.clock;
            if (now < panel.heard) panel.heard = now;
            const due = t => t > panel.heard && t <= now && now - t < 2;
            const sounds = panel.dos.filter(d => due(d.t)).map(d => panel.chimes[panel.groupOf(d.icon, d.label)])
                .concat(panel.ifs.filter(r => due(r.t)).map(() => panel.chimes.read));
            panel.heard = now;
            const sound = sounds.find(Boolean);
            if (sound && Sc2.inGame && Sc2.ticking)
                Quickshell.execDetached(["pw-play", `/usr/share/sounds/freedesktop/stereo/${sound}.oga`]);
        }
    }

    // Older plans: a row's icon is the first building or unit its text names.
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

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size + 3 }
        color: Theme.fg
        textFormat: Text.StyledText
        wrapMode: Text.WordWrap
    }

    Column {
        x: 28; y: 20; width: panel.width - 56
        spacing: 14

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
                            color: panel.colors[panel.groupOf(step.modelData.icon, step.modelData.label)]
                        }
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

        // What to do next, as cards like the tech path: icon, a word or two, and
        // the supply to do it at (your own build) or the time (scouts, army).
        Heading {
            name: "DO NEXT"
            detail: Sc2.phaseIndex >= 0 && Sc2.phases.length ? Sc2.phases[Sc2.phaseIndex].name.toLowerCase() + "  ·  @ = at this supply" : "@ = at this supply"
        }
        Grid {
            id: todo
            columns: 8; columnSpacing: 10; rowSpacing: 10
            readonly property real card: (parent.width - columnSpacing * (columns - 1)) / columns
            Repeater {
                model: panel.upcoming
                Rectangle {
                    id: step
                    required property var modelData
                    readonly property bool done: modelData.t <= Sc2.clock
                    readonly property bool isNext: !done && panel.dos[panel.next] && panel.dos[panel.next].t === modelData.t && panel.dos[panel.next].label === modelData.label
                    readonly property color tint: panel.colors[panel.groupOf(modelData.icon, modelData.label)]
                    width: todo.card; height: 132
                    radius: Theme.radius / 2
                    color: isNext ? Qt.alpha(tint, 0.25) : Qt.alpha(tint, 0.08)
                    border { width: isNext ? 3 : 1; color: isNext ? Theme.accent : Qt.alpha(tint, 0.6) }
                    Rectangle {
                        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 2
                        width: parent.width - 16; height: 4; radius: 2; color: step.tint
                    }
                    Sc2Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 8; size: 52; name: step.modelData.icon; color: step.tint }
                    Sc2Icon { visible: step.done; anchors { right: parent.right; top: parent.top; margins: 4 } size: 18; name: "done"; color: Theme.green }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 64; width: parent.width - 8
                        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        font { family: Theme.mono; pointSize: Theme.size; bold: true }
                        color: Theme.fg; text: step.modelData.label
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 92
                        font { family: Theme.mono; pointSize: Theme.size + 2; bold: true }
                        color: step.isNext ? Theme.accent : step.tint
                        text: step.modelData.supply ? "@" + step.modelData.supply
                            : step.isNext ? "in " + Math.ceil(step.modelData.t - Sc2.clock) + "s" : step.modelData.time
                    }
                }
            }
        }

        // If you see this, do that: the building or unit, then the action.
        Heading { visible: panel.watching.length > 0; name: "IF YOU SEE"; detail: "" }
        Grid {
            id: reads
            columns: 2; columnSpacing: 10; rowSpacing: 10
            Repeater {
                model: panel.watching
                Rectangle {
                    id: read
                    required property var modelData
                    width: (reads.parent.width - reads.columnSpacing) / 2; height: 96
                    radius: Theme.radius / 2
                    color: Qt.alpha(Theme.yellow, 0.1); border { width: 2; color: Qt.alpha(Theme.yellow, 0.6) }
                    Sc2Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; size: 64; name: read.modelData.icon; color: Theme.yellow }
                    Column {
                        x: 92; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 12; spacing: 4
                        Text { width: parent.width; elide: Text.ElideRight; font { family: Theme.mono; pointSize: Theme.size + 3; bold: true } color: Theme.yellow; text: read.modelData.what }
                        Text { width: parent.width; elide: Text.ElideRight; font { family: Theme.mono; pointSize: Theme.size + 3 } color: Theme.fg; text: Theme.glyph(0x2192) + " " + read.modelData.then }
                    }
                }
            }
        }
    }

    // NOW, always in the same place at the bottom: read in a glance. Left, this
    // session's focus and the next pro targets as big numbers; right, the
    // buildings to scout for (30 s ahead), large.
    Column {
        id: glance
        readonly property var target: Sc2.macro.find(m => m.t >= Sc2.clock) || Sc2.macro[Sc2.macro.length - 1] || null
        readonly property var look: Sc2.looks.filter(l => l.t <= Sc2.clock + 30).pop() || Sc2.looks[0] || null
        visible: target !== null || look !== null
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 28; rightMargin: 28; bottomMargin: 24 }
        spacing: 8
        Heading { name: "NOW"; detail: glance.target ? "pro targets by " + glance.target.time : "" }
        Row {
            width: parent.width
            spacing: 40
            Column {
                width: (parent.width - parent.spacing) / 2
                spacing: 8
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
            }
            Column {
                visible: glance.look !== null
                width: (parent.width - parent.spacing) / 2
                spacing: 6
                Text { font { family: Theme.mono; pointSize: Theme.size + 6; bold: true } color: Theme.aqua; text: "SCOUT FOR" }
                Row {
                    spacing: 12
                    Repeater {
                        model: glance.look ? glance.look.icons : []
                        Column {
                            id: seek
                            required property string modelData
                            width: 140; spacing: 2
                            Sc2Icon { id: seekIcon; anchors.horizontalCenter: parent.horizontalCenter; size: 96; name: seek.modelData; color: Theme.aqua }
                            Text {
                                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                font { family: Theme.mono; pointSize: Theme.size + 1; bold: true } color: Theme.aqua; text: seekIcon.label
                            }
                        }
                    }
                }
            }
        }
    }
}

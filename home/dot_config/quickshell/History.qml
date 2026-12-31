import Quickshell
import Quickshell.Io
import QtQuick

// Notifications you may have missed, under a bar button: mako's history
// (expired or dismissed) plus any still open, which do-not-disturb hides.
// mako keeps no times, so a row shows when the bar first saw it. Clicking an
// open one runs its default action (opens the chat...). Claude Code's
// notifications are left out. mako can't clear its history, so Clear hides
// everything up to now and dismisses the open ones.
PopupWindow {
    id: pop
    required property Item button
    property var entries: []     // newest first: { id, app, summary, body, open, action }
    property int seenId: -1      // highest id seen; -1 until the first read
    property int clearedId: -1   // highest id cleared; older rows stay hidden
    property var firstSeen: ({}) // id -> time the bar first saw it
    readonly property int unseen: entries.filter(e => e.id > seenId).length

    function toggle() {
        visible = !visible;
        if (visible) { refresh(); markSeen() }
    }
    function clear() {
        clearedId = entries.reduce((m, e) => Math.max(m, e.id), clearedId);
        entries = [];
        Theme.run("makoctl dismiss --all --no-history");
    }
    function markSeen() { seenId = entries.reduce((m, e) => Math.max(m, e.id), seenId) }
    function refresh() { if (!open.running && !hist.running) { open.running = true; hist.running = true } }

    property var openRaw: []
    property var histRaw: []
    function merge() {
        const now = new Date();
        const all = pop.openRaw.map(n => Object.assign({ open: true }, n))
            .concat(pop.histRaw.map(n => Object.assign({ open: false }, n)))
            .filter(n => n.app_name !== "volume" && !(n.summary || "").startsWith("Claude Code"));
        const out = [];
        const ids = new Set();
        for (const n of all) {
            if (ids.has(n.id)) continue;
            ids.add(n.id);
            if (!(n.id in pop.firstSeen)) pop.firstSeen[n.id] = now;
            out.push({ id: n.id, app: n.app_name || "", summary: n.summary || "", body: n.body || "",
                       open: n.open, action: !!(n.actions && n.actions["default"]) });
        }
        out.sort((a, b) => b.id - a.id);
        const top = out.length ? out[0].id : 0;
        // First read, or mako restarted (ids start again): nothing counts as new.
        if (pop.seenId < 0 || top < pop.seenId) pop.seenId = top;
        if (all.reduce((m, n) => Math.max(m, n.id), 0) < pop.clearedId) pop.clearedId = -1;
        pop.entries = out.filter(e => e.id > pop.clearedId);
    }

    Process {
        id: open
        command: Theme.host.concat(["makoctl", "list", "-j"])
        stdout: StdioCollector { onStreamFinished: { try { pop.openRaw = JSON.parse(text) } catch (e) { pop.openRaw = [] } } }
    }
    Process {
        id: hist
        command: Theme.host.concat(["makoctl", "history", "-j"])
        stdout: StdioCollector { onStreamFinished: { try { pop.histRaw = JSON.parse(text) } catch (e) { pop.histRaw = [] } pop.merge() } }
    }
    Timer { interval: 5000; running: !Hypr.paused; repeat: true; triggeredOnStart: true; onTriggered: pop.refresh() }

    anchor { item: pop.button; edges: Edges.Bottom; gravity: Edges.Bottom }
    visible: false
    color: "transparent"
    implicitWidth: 440
    implicitHeight: box.height + 8

    Timer { interval: 1200; running: pop.visible && !hover.hovered; onTriggered: pop.visible = false }

    Rectangle {
        id: box
        y: 8
        width: parent.width
        height: head.height + Math.min(rows.contentHeight, 600) + 18
        color: Theme.solid
        border.color: Theme.overlay
        radius: Theme.radius
        HoverHandler { id: hover }

        Item {
            id: head
            x: 16; y: 8
            width: parent.width - 32; height: 28
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Notifications"
                color: Theme.yellow
                font { family: Theme.ui; pixelSize: 13; bold: true }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 16
                Text {
                    text: "Show the last again"
                    visible: pop.histRaw.length > 0
                    color: again.containsMouse ? Theme.accent : Theme.muted
                    font { family: Theme.ui; pixelSize: 13 }
                    MouseArea {
                        id: again
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { Theme.run("makoctl restore"); pop.visible = false }
                    }
                }
                Text {
                    text: "Clear"
                    visible: pop.entries.length > 0
                    color: wipe.containsMouse ? Theme.accent : Theme.muted
                    font { family: Theme.ui; pixelSize: 13 }
                    MouseArea {
                        id: wipe
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: pop.clear()
                    }
                }
            }
        }

        ListView {
            id: rows
            x: 6; y: head.y + head.height + 4
            width: parent.width - 12
            height: Math.min(contentHeight, 600)
            clip: true
            model: pop.entries
            footer: Text {
                visible: pop.entries.length === 0
                height: visible ? 32 : 0
                x: 10
                verticalAlignment: Text.AlignVCenter
                text: "Nothing yet"
                color: Theme.muted
                font { family: Theme.ui; pixelSize: 14 }
            }
            delegate: Item {
                id: row
                required property var modelData
                width: rows.width
                height: col.implicitHeight + 14

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: pick.containsMouse && row.modelData.action ? Theme.surface : "transparent"
                }
                Column {
                    id: col
                    x: 10; y: 7
                    width: parent.width - 20
                    spacing: 2
                    Row {
                        spacing: 8
                        Text {
                            text: row.modelData.app
                            textFormat: Text.PlainText
                            color: Theme.blue
                            font { family: Theme.ui; pixelSize: 12 }
                        }
                        Text {
                            text: row.modelData.open ? "open" : Qt.formatTime(pop.firstSeen[row.modelData.id], "HH:mm")
                            color: row.modelData.open ? Theme.yellow : Theme.muted
                            font { family: Theme.ui; pixelSize: 12 }
                        }
                    }
                    Text {
                        width: col.width
                        text: row.modelData.summary
                        textFormat: Text.PlainText
                        color: Theme.fg
                        elide: Text.ElideRight
                        font { family: Theme.ui; pixelSize: 14 }
                    }
                    Text {
                        width: col.width
                        visible: text !== ""
                        text: row.modelData.body
                        textFormat: Text.PlainText
                        color: Theme.muted
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font { family: Theme.ui; pixelSize: 13 }
                    }
                }
                MouseArea {
                    id: pick
                    anchors.fill: parent
                    enabled: row.modelData.open && row.modelData.action
                    hoverEnabled: true
                    onClicked: { pop.visible = false; Theme.run(`makoctl invoke -n ${row.modelData.id}`) }
                }
            }
        }
    }
}

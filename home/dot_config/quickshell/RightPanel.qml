import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick

// Right panel, personal: time, weather, music, the visualiser, calendar and
// events. The visualiser runs at the monitor's
// refresh rate; everything else changes only when it has to.
PanelWindow {
    id: panel
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell-right"
    exclusionMode: ExclusionMode.Ignore // Zone.qml reserves its space
    anchors { top: true; bottom: true; right: true }
    margins { top: Theme.barZone + Theme.gapOuter; bottom: Theme.gapOuter; right: Theme.panelEdge }
    implicitWidth: Theme.panelWidth
    color: Theme.bg

    readonly property string home: Quickshell.env("HOME")
    function col(c, s) { return "<font color='" + c + "'>" + s + "</font>" }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ── Weather from wttr.in: now, sunrise, sunset and the moon, every 30 min.
    // The town is weather.json, from [data.weather] in chezmoi.toml (not in Git).
    property var weather: null
    FileView { id: town; path: panel.home + "/.config/quickshell/weather.json"; blockLoading: true }
    Process {
        id: weatherFetch
        // wttr.in answers curl in plain text, and browsers in HTML.
        command: ["curl", "-fsm", "10", "https://wttr.in/" + encodeURIComponent(panel.place) + "?format=%t|%f|%C|%S|%s|%M"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("|");
                if (f.length !== 6 || !f[0].includes("\u00b0")) return; // keep the last good reading
                const phases = ["New", "Waxing crescent", "First quarter", "Waxing gibbous", "Full",
                    "Waning gibbous", "Last quarter", "Waning crescent"];
                panel.weather = {
                    temp: f[0], feels: f[1], cond: f[2].trim(),
                    rise: f[3].slice(0, 5), set: f[4].slice(0, 5),
                    moon: phases[Math.floor((parseInt(f[5]) * 8 + 15) / 30) % 8]
                };
            }
        }
    }
    readonly property string place: { try { return JSON.parse(town.text()) } catch (e) { return "" } }
    function fetchWeather() { weatherFetch.running = true }
    Timer { interval: 30 * 60000; running: !Hypr.paused; repeat: true; triggeredOnStart: true; onTriggered: panel.fetchWeather() }

    // ── Now playing: any MPRIS player, the playing one first ────────────────
    readonly property var player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) || ps[0] || null;
    }
    // MPRIS doesn't announce position changes; ask once a second, glide between.
    Timer {
        interval: 1000; running: panel.player !== null && !Hypr.paused; repeat: true
        onTriggered: panel.player.positionChanged()
    }
    function mmss(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    // ── Visualiser: cava's raw frames, 58 bars of 0-32, at the refresh rate ──
    property var eq: []
    readonly property int fps: Hypr.refreshRate // 0 until known
    // Started a moment after the rate (or the pause) changes, once the command has it.
    readonly property bool eqWanted: !Hypr.paused && fps > 0
    onEqWantedChanged: Qt.callLater(() => cava.running = panel.eqWanted)
    Process {
        id: cava
        command: Theme.host.concat(["sh", "-c", `c=\${XDG_RUNTIME_DIR:-/tmp}/quickshell-cava.conf
            printf '[general]\\nbars = 58\\nframerate = %s\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 32\\nbar_delimiter = 59\\nframe_delimiter = 10\\n' "$1" > "$c"
            PATH=/usr/bin:/home/linuxbrew/.linuxbrew/bin:$PATH exec cava -p "$c"`, "sh", String(panel.fps)])
        stdout: SplitParser { onRead: line => panel.eq = line.split(";").slice(0, 58).map(Number) }
    }

    // ── Events (GNOME Calendar's store) via calendar-events, every 5 minutes
    property var events: []
    Process {
        id: eventsProc
        running: true
        command: Theme.host.concat([panel.home + "/.local/bin/calendar-events"])
        stdout: StdioCollector { onStreamFinished: { try { panel.events = JSON.parse(text) } catch (e) {} } }
    }
    Timer { interval: 5 * 60000; running: !Hypr.paused; repeat: true; onTriggered: eventsProc.running = true }

    readonly property var upcoming: {
        const now = clock.date.getTime() / 1000;
        const day0 = new Date(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()).getTime() / 1000;
        const rows = [];
        let last = "";
        for (const e of events.filter(e => e.allday || e.t >= now - 3600).slice(0, 9)) {
            const d = new Date(e.t * 1000);
            const key = d.toDateString();
            if (key !== last) {
                const diff = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() / 1000 - day0) / 86400);
                rows.push({ day: diff === 0 ? "Today" : diff === 1 ? "Tomorrow" : Qt.formatDate(d, "ddd dd MMM"), gap: last !== "" });
                last = key;
            }
            rows.push({ when: e.allday ? "all day" : Qt.formatTime(d, "HH:mm"), colour: "#" + e.colour, title: e.title });
        }
        return rows;
    }

    // This month, Monday first: today in yellow, days with events in blue.
    readonly property string calendar: {
        const d = clock.date, y = d.getFullYear(), m = d.getMonth(), today = d.getDate();
        const busy = new Set(events.map(e => new Date(e.t * 1000))
            .filter(e => e.getFullYear() === y && e.getMonth() === m).map(e => e.getDate()));
        const title = Qt.formatDate(d, "MMMM yyyy");
        const pad = Math.floor((20 - title.length) / 2);
        const lines = [col(Theme.blue, " ".repeat(pad) + title), col(Theme.muted, "Mo Tu We Th Fr Sa Su")];
        let line = "   ".repeat((new Date(y, m, 1).getDay() + 6) % 7);
        const days = new Date(y, m + 1, 0).getDate();
        for (let i = 1; i <= days; i++) {
            const n = String(i).padStart(2, " ");
            line += (i === today ? col(Theme.yellow, n) : busy.has(i) ? col(Theme.blue, n) : n) + " ";
            if ((new Date(y, m, i).getDay()) === 0 || i === days) { lines.push(line.replace(/ $/, "")); line = "" }
        }
        return lines.join("\n").replace(/ /g, "&nbsp;").replace(/<font&nbsp;/g, "<font ").replace(/\n/g, "<br>");
    }

    // ── Layout: inside a 28 px margin; the columns are set for a 696 px panel ─
    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size }
        color: Theme.fg
        textFormat: Text.StyledText
    }

    Column {
        x: 28; y: 28; width: panel.width - 56

        T { font { family: Theme.ui; weight: Font.Thin; pointSize: 96 } text: Qt.formatTime(clock.date, "HH:mm") }
        T {
            topPadding: 10
            font { family: Theme.ui; weight: Font.Light; pointSize: 20 }
            color: Theme.muted
            text: Qt.formatDate(clock.date, "dddd dd MMMM yyyy")
        }
        Item { width: 1; height: 12 }
        Row {
            spacing: 14
            visible: panel.weather !== null
            T { id: tempText; font { family: Theme.ui; weight: Font.Light; pointSize: 20 } text: panel.weather ? panel.weather.temp : "" }
            T { anchors.baseline: tempText.baseline; text: panel.weather ? panel.weather.cond : "" }
            T { anchors.baseline: tempText.baseline; color: Theme.muted; text: panel.weather ? "feels " + panel.weather.feels : "" }
        }
        T { visible: panel.weather === null; color: Theme.muted; text: "Weather unavailable" }
        Item {
            width: parent.width; height: 19
            visible: panel.weather !== null
            T {
                text: panel.weather ? panel.col(Theme.yellow, Theme.glyph(0xF059C)) + " " + panel.weather.rise +
                    "&nbsp;&nbsp;&nbsp;" + panel.col(Theme.red, Theme.glyph(0xF059B)) + " " + panel.weather.set : ""
            }
            T {
                anchors.right: parent.right; color: Theme.muted
                text: panel.weather ? Theme.glyph(0xF0F66) + " " + panel.weather.moon + " moon" : ""
            }
        }

        Heading { name: "NOW PLAYING" }
        Item { width: 1; height: 4 }
        T { visible: !panel.player; color: Theme.muted; text: "Nothing playing" }
        Column {
            visible: !!panel.player
            width: parent.width
            T {
                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                font { family: Theme.ui; weight: Font.DemiBold; pointSize: 18 }
                text: panel.player ? panel.player.trackTitle : ""
            }
            T { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: panel.player ? panel.player.trackArtist : "" }
            T { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: Theme.muted; text: panel.player ? panel.player.trackAlbum : "" }
            Item { width: 1; height: 19 }
            Item {
                width: parent.width; height: 19
                T {
                    id: playIcon
                    color: panel.player && panel.player.isPlaying ? Theme.green : Theme.muted
                    text: Theme.glyph(panel.player && panel.player.isPlaying ? 0xF040A : 0xF03E4)
                }
                Item { // progress: a thin rule, the played part thicker, gliding between position reads
                    id: progress
                    x: playIcon.width + 10; width: 470; height: parent.height
                    property real frac: panel.player && panel.player.length > 0 ? panel.player.position / panel.player.length : 0
                    Behavior on frac { NumberAnimation { duration: 1000 } }
                    Rectangle { y: parent.height / 2; width: parent.width; height: 1; color: Theme.purple; opacity: 0.6 }
                    Rectangle { y: parent.height / 2 - 1; width: parent.width * Math.min(1, progress.frac); height: 3; color: Theme.purple }
                }
                T {
                    anchors.right: parent.right; color: Theme.muted
                    text: panel.player ? panel.mmss(panel.player.position) + " / " + panel.mmss(panel.player.length) : ""
                }
            }
        }
        Item { width: 1; height: 10 }
        Item { // visualiser: block bars four rows high, coloured by row as before
            id: eqBox
            width: parent.width; height: 88
            readonly property var rowColours: [Theme.purple, Theme.red, Theme.orange, Theme.yellow]
            Repeater {
                model: 58
                Item {
                    required property int index
                    readonly property real v: panel.eq[index] || 0
                    x: index * eqBox.width / 58; width: eqBox.width / 58 - 1; height: eqBox.height
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            readonly property real cell: eqBox.height / 4
                            width: parent.width
                            height: cell * Math.max(0, Math.min(8, parent.v - index * 8)) / 8
                            y: eqBox.height - (index + 1) * cell + (cell - height)
                            color: eqBox.rowColours[index]
                        }
                    }
                }
            }
        }

        Heading { name: "CALENDAR" }
        T { x: 122; font { family: Theme.mono; pointSize: 20 } text: panel.calendar }

        Heading { name: "UPCOMING" }
        T { visible: panel.upcoming.length === 0; color: Theme.muted; text: "Nothing in the next two weeks" }
        Repeater {
            model: panel.upcoming
            Item {
                required property var modelData
                width: 640; height: modelData.day ? (modelData.gap ? 25 : 19) : 19
                T { visible: !!modelData.day; anchors.bottom: parent.bottom; color: Theme.blue; text: modelData.day || "" }
                T { visible: !modelData.day; x: 12; color: Theme.muted; text: modelData.when || "" }
                T { visible: !modelData.day; x: 102; color: modelData.colour || Theme.fg; text: Theme.glyph(0x25CF) }
                T {
                    visible: !modelData.day; x: 124; width: 640 - x
                    elide: Text.ElideRight; textFormat: Text.PlainText; text: modelData.title || ""
                }
            }
        }
    }
}

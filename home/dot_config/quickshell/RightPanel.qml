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

    // ── Weather from Open-Meteo: now, sunrise and sunset every 30 min; the moon
    // is worked out here. The spot is weather.json, from [data.weather] in
    // chezmoi.toml (not in Git).
    property var weather: null
    FileView { id: spot; path: panel.home + "/.config/quickshell/weather.json"; blockLoading: true }
    readonly property var place: { try { return JSON.parse(spot.text()) } catch (e) { return {} } }
    // WMO weather codes, as Open-Meteo documents them.
    readonly property var wmo: ({
        0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Overcast", 45: "Fog", 48: "Freezing fog",
        51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
        61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
        71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains",
        80: "Light showers", 81: "Showers", 82: "Heavy showers", 85: "Snow showers", 86: "Heavy snow showers",
        95: "Thunderstorm", 96: "Thunderstorm, hail", 99: "Thunderstorm, hail"
    })
    // Age in a mean synodic month since the new moon of 6 Jan 2000, 18:14 UTC.
    function moonPhase(d) {
        const p = ((d - Date.UTC(2000, 0, 6, 18, 14)) / 86400000 / 29.530589) % 1;
        return ["New", "Waxing crescent", "First quarter", "Waxing gibbous", "Full",
            "Waning gibbous", "Last quarter", "Waning crescent"][Math.round(p * 8) % 8];
    }
    Process {
        id: weatherFetch
        onExited: code => { if (code !== 0) weatherRetry.start() }
        command: ["curl", "-fsm", "10", "https://api.open-meteo.com/v1/forecast?latitude=" + panel.place.latitude +
            "&longitude=" + panel.place.longitude + "&current=temperature_2m,apparent_temperature,weather_code" +
            "&daily=sunrise,sunset&timezone=auto&forecast_days=1"]
        stdout: StdioCollector {
            onStreamFinished: {
                let r;
                try { r = JSON.parse(text) } catch (e) { return } // keep the last good reading
                if (!r.current || !r.daily) return;
                const c = r.current;
                panel.weather = {
                    temp: c.temperature_2m.toFixed(1) + "°C", feels: Math.round(c.apparent_temperature) + "°C",
                    cond: panel.wmo[c.weather_code] || "",
                    rise: r.daily.sunrise[0].slice(11, 16), set: r.daily.sunset[0].slice(11, 16),
                    moon: panel.moonPhase(Date.now())
                };
            }
        }
    }
    function fetchWeather() { if (panel.place.latitude !== undefined) weatherFetch.running = true }
    Timer { id: weatherRetry; interval: 60000; onTriggered: if (!Hypr.paused) panel.fetchWeather() }
    Timer { interval: 30 * 60000; running: !Hypr.paused; repeat: true; triggeredOnStart: true; onTriggered: panel.fetchWeather() }

    // ── Now playing: Spotify only, so browser videos never take it over ─────
    readonly property var player: Mpris.players.values.find(p => p.dbusName === "org.mpris.MediaPlayer2.spotify") || null
    // MPRIS doesn't announce position changes; ask once a second, glide between.
    Timer {
        interval: 1000; running: panel.player !== null && !Hypr.paused; repeat: true
        onTriggered: panel.player.positionChanged()
    }
    function mmss(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    // ── Visualiser: cava's raw frames, 58 bars of 0-32, at up to 120 fps ──
    // (bars have 33 heights: faster mostly repeats them). A frame like the last
    // one (silence) isn't redrawn.
    property var eq: []
    property string eqLine: ""
    readonly property int fps: Math.min(120, Hypr.refreshRate) // 0 until known
    // Started a moment after the rate (or the pause) changes, once the command has it.
    readonly property bool eqWanted: !Hypr.paused && !Hypr.theatre && fps > 0
    onEqWantedChanged: Qt.callLater(() => cava.running = panel.eqWanted)
    Timer { id: cavaRestart; interval: 10000; onTriggered: cava.running = panel.eqWanted }
    Process {
        id: cava
        onExited: cavaRestart.start()
        command: Theme.host.concat(["sh", "-c", `c=\${XDG_RUNTIME_DIR:-/tmp}/quickshell-cava.conf
            printf '[general]\\nbars = 58\\nframerate = %s\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 32\\nbar_delimiter = 59\\nframe_delimiter = 10\\n' "$1" > "$c"
            PATH=/usr/bin:/home/linuxbrew/.linuxbrew/bin:$PATH exec cava -p "$c"`, "sh", String(panel.fps)])
        stdout: SplitParser { onRead: line => { if (line === panel.eqLine) return; panel.eqLine = line; panel.eq = line.split(";").slice(0, 58).map(Number) } }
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

    // ── Layout: inside a 28 px margin; the columns follow the panel's width ────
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
                    x: playIcon.width + 10; width: playTime.x - x - 10; height: parent.height
                    property real frac: panel.player && panel.player.length > 0 ? panel.player.position / panel.player.length : 0
                    Behavior on frac { NumberAnimation { duration: 1000 } }
                    Rectangle { y: parent.height / 2; width: parent.width; height: 1; color: Theme.purple; opacity: 0.6 }
                    Rectangle { y: parent.height / 2 - 1; width: parent.width * Math.min(1, progress.frac); height: 3; color: Theme.purple }
                }
                T {
                    id: playTime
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
        T { x: (parent.width - width) / 2; font { family: Theme.mono; pointSize: 20 } text: panel.calendar }

        Heading { name: "UPCOMING" }
        T { visible: panel.upcoming.length === 0; color: Theme.muted; text: "Nothing in the next two weeks" }
        Repeater {
            model: panel.upcoming
            Item {
                required property var modelData
                width: parent.width; height: modelData.day ? (modelData.gap ? 25 : 19) : 19
                T { visible: !!modelData.day; anchors.bottom: parent.bottom; color: Theme.blue; text: modelData.day || "" }
                T { visible: !modelData.day; x: 12; color: Theme.muted; text: modelData.when || "" }
                T { visible: !modelData.day; x: 102; color: modelData.colour || Theme.fg; text: Theme.glyph(0x25CF) }
                T {
                    visible: !modelData.day; x: 124; width: parent.width - x
                    elide: Text.ElideRight; textFormat: Text.PlainText; text: modelData.title || ""
                }
            }
        }
    }
}

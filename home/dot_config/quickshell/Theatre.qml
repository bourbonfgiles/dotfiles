import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// The theatre (Super+A, or `qs ipc call theatre toggle`): full screen on the
// focused monitor, over the bar and panels, for sitting back with the music.
// Three columns, 26/48/26: the cover as a turning record, a spectrum analyser
// (cava), and synced lyrics from LRCLIB, over the track's colours. Esc or a
// click closes it, Space plays and pauses, the arrows skip. While it is open
// the wallpaper and the right panel's visualiser stop (Hypr.theatre).
// hypridle opens it on its own after 5 idle minutes with music playing
// (ambient: any key or click only closes it), and a card announces each new
// track while it is closed.
Scope {
    id: theatre
    property bool open: false
    property bool ambient: false
    onOpenChanged: {
        Hypr.theatre = open;
        if (open) { readPosition(); if (lyricsFor !== trackKey) fetchLyrics() }
        else ambient = false;
    }

    IpcHandler {
        target: "theatre"
        function toggle(): void { theatre.open = !theatre.open }
        function open(): void { theatre.open = true }
        function close(): void { theatre.open = false }
        // hypridle's: open when idle with music playing; close on input, if it opened it.
        function idle(): void { if (theatre.playing && !theatre.open && !Hypr.paused) { theatre.ambient = true; theatre.open = true } }
        function wake(): void { if (theatre.ambient) theatre.open = false }
    }

    // ── The player: Spotify only (as RightPanel) ────────────────────────────
    readonly property var player: Mpris.players.values.find(p => p.dbusName === "org.mpris.MediaPlayer2.spotify") || null
    readonly property bool playing: !!player && player.isPlaying
    readonly property string art: player ? player.trackArtUrl : ""
    readonly property string title: player ? player.trackTitle : ""
    // YouTube's auto-generated channels: "Neil Young - Topic".
    readonly property string artist: player ? player.trackArtist.replace(/ - Topic$/, "") : ""
    readonly property string album: player ? player.trackAlbum : ""
    readonly property real length: player && player.length > 0 ? player.length : 0

    // MPRIS doesn't announce position changes: read it each second, and in
    // between count on from the last read, so the lyrics keep time smoothly.
    property real readPos: 0
    property real readAt: 0
    property real pos: 0
    function readPosition() {
        if (!player) return;
        player.positionChanged();
        readPos = player.position;
        readAt = Date.now();
    }
    Timer { interval: 1000; running: theatre.open && !!theatre.player; repeat: true; onTriggered: theatre.readPosition() }
    Timer {
        interval: 50; running: theatre.open && !!theatre.player; repeat: true
        onTriggered: theatre.pos = theatre.readPos + (theatre.playing ? (Date.now() - theatre.readAt) / 1000 : 0)
    }
    function mmss(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    // ── Lyrics from LRCLIB: an exact match, else a search, else a search
    // without "(2016 Remaster)" and the like. Synced lines carry their time.
    readonly property string trackKey: artist + "\n" + title
    onTrackKeyChanged: {
        beatGaps = []; bpm = 0;
        if (open) { fetchLyrics(); pwSignal.running = true }
        else if (settled && playing && title !== "" && !Hypr.paused) { toast = true; toastTimer.restart() }
    }

    // ── The new-track card: 5 s at the top. Not for the track already playing
    // when the shell starts.
    property bool toast: false
    property bool settled: false
    Timer { running: true; interval: 3000; onTriggered: theatre.settled = true }
    Timer { id: toastTimer; interval: 5000; onTriggered: theatre.toast = false }
    property string lyricsFor: ""
    property var lines: []      // [{ t: seconds, text }]; t is -1 for plain lyrics
    property bool synced: false
    property bool fetching: false
    function fetchLyrics() {
        lyricsFor = trackKey;
        lines = []; synced = false;
        if (!title) return;
        const bare = title.replace(/\s*[\(\[][^\)\]]*(remaster|live|version|edit|mono|stereo|mix)[^\)\]]*[\)\]]/ig, "").trim();
        lrc.key = trackKey;
        lrc.command = ["sh", "-c", `curl -fsGm 10 https://lrclib.net/api/get --data-urlencode "artist_name=$1" --data-urlencode "track_name=$2" \
                --data-urlencode "album_name=$3" --data-urlencode "duration=$4" ||
            curl -fsGm 10 https://lrclib.net/api/search --data-urlencode "artist_name=$1" --data-urlencode "track_name=$2" ||
            curl -fsGm 10 https://lrclib.net/api/search --data-urlencode "artist_name=$1" --data-urlencode "track_name=$5"`,
            "sh", artist, title, album, String(Math.round(length)), bare];
        fetching = true;
        lrc.running = false;
        Qt.callLater(() => lrc.running = true);
    }
    Process {
        id: lrc
        property string key: ""
        stdout: StdioCollector {
            onStreamFinished: {
                theatre.fetching = false;
                if (lrc.key !== theatre.trackKey) return; // a newer track's fetch is on its way
                let r;
                try { r = JSON.parse(text) } catch (e) { return }
                // Synced lyrics only keep time with the same recording: within 3 s
                // of the track's length (a live take or a remaster's intro differs).
                // Otherwise they're shown as plain lyrics, scrolled with the track.
                const fits = x => !theatre.length || !x.duration || Math.abs(x.duration - theatre.length) <= 3;
                const list = Array.isArray(r) ? r : [r];
                r = list.find(x => x.syncedLyrics && fits(x)) || list.find(x => x.plainLyrics || x.syncedLyrics) || null;
                if (!r) return;
                if (r.syncedLyrics && fits(r)) {
                    const out = [];
                    for (const l of r.syncedLyrics.split("\n")) {
                        const m = l.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s?(.*)$/);
                        if (m) out.push({ t: Number(m[1]) * 60 + Number(m[2]), text: m[3] });
                    }
                    theatre.lines = out;
                    theatre.synced = out.length > 0;
                } else {
                    const plain = r.plainLyrics || r.syncedLyrics.replace(/^\[[^\]]*\]\s?/gm, "");
                    theatre.lines = plain.split("\n").map(text => ({ t: -1, text }));
                }
            }
        }
        onExited: theatre.fetching = false
    }
    // The line being sung: the last one started, a quarter second early to read ahead.
    readonly property int current: {
        if (!synced) return -1;
        let i = -1;
        for (let k = 0; k < lines.length && lines[k].t <= pos + 0.25; k++) i = k;
        return i;
    }

    // ── Spectrum: cava, mono, 128 bands from 20 Hz to 20 kHz at the monitor's
    // refresh rate (up to maxFps), only while open; light smoothing, so it's
    // quick. Levels are cava's auto-scaled 0-1, drawn in dB over a 48 dB range
    // as an analyser would. Each band's peak holds, then falls 0.5 of the range
    // a second.
    readonly property int bands: 128
    readonly property real lowHz: 20
    readonly property real highHz: 20000
    readonly property real range: 48 // dB shown
    readonly property int maxFps: 120
    readonly property int fps: Math.min(maxFps, Hypr.refreshRate || 60)
    function db(v) { return v > 0.0001 ? 20 * Math.log10(v) : -Infinity }
    function fill(v) { return Math.max(0, Math.min(1, (db(v) + range) / range)) } // 0-1 of the scale
    property var eq: []
    property var peaks: []
    property real bass: 0
    // Stereo levels for the meters: a second cava, one band per channel.
    property real left: 0
    property real right: 0
    property real leftPeak: 0
    property real rightPeak: 0
    // The VU needles: the levels with a VU's ballistics, about 300 ms to settle.
    property real vuLeft: 0
    property real vuRight: 0

    // ── Beat: a kick is the bass jumping well above its recent average. The
    // gaps between kicks give the tempo; pulse is 1 on a kick, fading over 220 ms.
    property real bassAvg: 0
    property real beatAt: 0
    property real pulse: 0
    property var beatGaps: []
    property int bpm: 0
    function onFrame(raw) {
        const now = Date.now(), b = bass;
        bassAvg += (b - bassAvg) / (fps * 0.8);
        if (b > 0.25 && b > bassAvg * 1.3 && now - beatAt > 280) {
            const gap = now - beatAt;
            if (beatAt && gap < 1500) beatGaps = beatGaps.concat([gap]).slice(-16);
            beatAt = now;
        }
        pulse = Math.max(0, 1 - (now - beatAt) / 220);
    }
    Process {
        id: cava
        running: theatre.open
        command: Theme.host.concat(["sh", "-c", `c=\${XDG_RUNTIME_DIR:-/tmp}/quickshell-theatre-cava.conf
            printf '[general]\\nbars = %s\\nframerate = %s\\nlower_cutoff_freq = %s\\nhigher_cutoff_freq = %s\\n[smoothing]\\nnoise_reduction = 30\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 1000\\nbar_delimiter = 59\\nframe_delimiter = 10\\nchannels = mono\\nmono_option = average\\n' "$1" "$2" "$3" "$4" > "$c"
            PATH=/usr/bin:/home/linuxbrew/.linuxbrew/bin:$PATH exec cava -p "$c"`,
            "sh", String(theatre.bands), String(theatre.fps), String(theatre.lowHz), String(theatre.highHz)])
        stdout: SplitParser {
            onRead: line => {
                const raw = line.split(";").slice(0, theatre.bands).map(x => Number(x) / 1000);
                const v = raw.map(theatre.fill);
                const p = theatre.peaks;
                theatre.peaks = v.map((x, i) => Math.max(x, (p[i] || 0) - 0.5 / theatre.fps));
                theatre.eq = v;
                theatre.bass = ((raw[0] || 0) + (raw[1] || 0) + (raw[2] || 0) + (raw[3] || 0)) / 4;
                theatre.onFrame(raw);
            }
        }
        onRunningChanged: if (!running) { theatre.eq = []; theatre.peaks = []; theatre.bass = 0 }
    }
    Process {
        id: levels
        running: theatre.open
        command: Theme.host.concat(["sh", "-c", `c=\${XDG_RUNTIME_DIR:-/tmp}/quickshell-theatre-levels.conf
            printf '[general]\\nbars = 2\\nframerate = %s\\n[smoothing]\\nnoise_reduction = 20\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 1000\\nbar_delimiter = 59\\nframe_delimiter = 10\\nchannels = stereo\\n' "$1" > "$c"
            PATH=/usr/bin:/home/linuxbrew/.linuxbrew/bin:$PATH exec cava -p "$c"`, "sh", String(theatre.fps)])
        stdout: SplitParser {
            onRead: line => {
                const [l, r] = line.split(";").map(x => theatre.fill(Number(x) / 1000));
                theatre.left = l || 0; theatre.right = r || 0;
                theatre.leftPeak = Math.max(theatre.left, theatre.leftPeak - 0.4 / theatre.fps);
                const k = 1 - Math.exp(-1 / (theatre.fps * 0.1));
                theatre.vuLeft += (theatre.left - theatre.vuLeft) * k;
                theatre.vuRight += (theatre.right - theatre.vuRight) * k;
                theatre.rightPeak = Math.max(theatre.right, theatre.rightPeak - 0.4 / theatre.fps);
            }
        }
        onRunningChanged: if (!running) { theatre.left = theatre.right = theatre.leftPeak = theatre.rightPeak = theatre.vuLeft = theatre.vuRight = 0 }
    }
    // The readouts change 8 times a second, not with every frame: text is costly to redraw.
    // ── The signal: the playing stream's format, from PipeWire, as
    // "SPOTIFY · 44.1 kHz · 32-bit float · stereo". Read on opening, on each
    // track, and every 10 s while open.
    property string source: ""
    Process {
        id: pwSignal
        command: ["sh", "-c", `PATH=/usr/bin:/home/linuxbrew/.linuxbrew/bin:$PATH pw-dump | jq -c '[.[]
            | select(.type == "PipeWire:Interface:Node" and .info.props["media.class"] == "Stream/Output/Audio")
            | { app: .info.props["application.name"], state: .info.state, fmt: (.info.params.Format[0] // null) }]'`]
        stdout: StdioCollector {
            onStreamFinished: {
                let list;
                try { list = JSON.parse(text) } catch (e) { return }
                const id = (theatre.player ? theatre.player.identity : "").toLowerCase();
                const live = list.filter(x => x.fmt && x.state === "running");
                const it = live.find(x => (x.app || "").toLowerCase() === id) || live[0];
                if (!it) { theatre.source = ""; return }
                const f = it.fmt, bits = { F32LE: "32-bit float", F64LE: "64-bit float", S16LE: "16-bit", S24LE: "24-bit", S24_32LE: "24-bit", S32LE: "32-bit" };
                theatre.source = [(it.app || "").toUpperCase(), (f.rate / 1000).toFixed(1).replace(/\.0$/, "") + " kHz",
                    bits[f.format] || f.format, f.channels === 2 ? "stereo" : f.channels === 1 ? "mono" : f.channels + " ch"].join("  ·  ");
            }
        }
    }
    Timer { interval: 10000; running: theatre.open; repeat: true; triggeredOnStart: true; onTriggered: pwSignal.running = true }

    // ── The scope: the raw signal from the default output, 44.1 kHz stereo,
    // 60 chunks a second (pw-record, one line of samples per chunk from od).
    readonly property int scopeRate: 44100
    readonly property int chunk: Math.round(scopeRate / 60)
    property var oscBuf: []        // the last 2048 samples of (L+R)/2, -1 to 1
    property bool scopeLive: false
    property double lastScope: 0
    signal scopeFrame()
    function onScope(line) {
        const n = line.trim().split(/\s+/), m = [];
        for (let i = 0; i + 1 < n.length; i += 2) m.push((Number(n[i]) + Number(n[i + 1])) / 65536);
        if (!m.length) return;
        oscBuf = oscBuf.concat(m).slice(-2048);
        scopeLive = true; lastScope = Date.now();
        scopeFrame();
    }
    Process {
        id: scope
        running: theatre.open
        // od ends when the pipe goes, and takes pw-record with it.
        command: Theme.host.concat(["sh", "-c", `/usr/bin/pw-record --raw -P '{ stream.capture.sink=true node.name=quickshell-theatre-scope }' \
            --rate $1 --channels 2 --format s16 - 2>/dev/null | exec /usr/bin/stdbuf -oL /usr/bin/od -An -v -td2 -w$2`,
            "sh", String(theatre.scopeRate), String(theatre.chunk * 4)])
        stdout: SplitParser { onRead: line => theatre.onScope(line) }
        onRunningChanged: if (!running) theatre.oscBuf = []
    }
    // Paused or silent: keep the traces fading out.
    Timer {
        interval: 50; running: theatre.open; repeat: true
        onTriggered: if (Date.now() - theatre.lastScope > 100) { theatre.scopeLive = false; theatre.scopeFrame() }
    }

    property string peakHz: "—"
    property string leftDb: "−∞"
    property string rightDb: "−∞"
    function dbText(f) { return f <= 0 ? "−∞" : ((f - 1) * range).toFixed(1).replace("-", "−") }
    Timer {
        interval: 125; running: theatre.open; repeat: true
        onTriggered: {
            let best = -1, at = 0;
            theatre.eq.forEach((x, i) => { if (x > best) { best = x; at = i } });
            theatre.peakHz = best > 0.05 ? theatre.hzAt(theatre.bandHz(at)) : "—";
            theatre.leftDb = theatre.dbText(theatre.leftPeak);
            theatre.rightDb = theatre.dbText(theatre.rightPeak);
            // The tempo: the median gap, folded into 75-180 BPM.
            if (theatre.beatGaps.length >= 4) {
                const g = theatre.beatGaps.slice().sort((a, b) => a - b)[theatre.beatGaps.length >> 1];
                let b = 60000 / g;
                while (b < 75) b *= 2;
                while (b > 180) b /= 2;
                theatre.bpm = Math.round(b);
            }
        }
    }
    // Bands are spaced evenly in log frequency: a band's centre, a frequency's
    // place across the plot (0-1), and frequencies as an analyser labels them.
    function bandHz(i) { return lowHz * Math.pow(highHz / lowHz, (i + 0.5) / bands) }
    function across(f) { return Math.log(f / lowHz) / Math.log(highHz / lowHz) }
    function hzAt(f) { return f >= 1000 ? (f / 1000).toFixed(f >= 10000 ? 0 : 1).replace(/\.0$/, "") + " kHz" : Math.round(f) + " Hz" }

    // The analyser's colours, low to high, as the VU meters' backlight: deep
    // blue, blue, aqua, then nearly white at the top.
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function cool(v) {
        const s = [Qt.darker(Theme.blue, 1.7), Theme.blue, Theme.aqua, Qt.lighter(Theme.aqua, 1.45)];
        const x = Math.max(0, Math.min(0.999, v)) * (s.length - 1), i = Math.floor(x);
        return mix(s[i], s[i + 1], x - i);
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool here: Quickshell.screens.length === 1 || modelData.name === Hypr.monitor
            visible: here && (theatre.open || stage.opacity > 0)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-theatre"
            WlrLayershell.keyboardFocus: theatre.open && here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"

            Item {
                id: stage
                anchors.fill: parent
                opacity: theatre.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                // Opening, everything settles in from slightly smaller.
                scale: theatre.open ? 1 : 0.97
                Behavior on scale { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape || theatre.ambient) theatre.open = false;
                    else if (!theatre.player) return;
                    else if (event.key === Qt.Key_Space) theatre.player.togglePlaying();
                    else if (event.key === Qt.Key_Right && theatre.player.canGoNext) theatre.player.next();
                    else if (event.key === Qt.Key_Left && theatre.player.canGoPrevious) theatre.player.previous();
                    else return;
                    event.accepted = true;
                }
                MouseArea { anchors.fill: parent; onClicked: theatre.open = false }

                // ── Backdrop: the art shrunk to a few pixels and stretched, so only
                // its colours remain, then blurred, dimmed and cross-faded between
                // tracks. One cached layer: redrawn only while it changes, not with
                // every spectrum frame.
                Item {
                anchors.fill: parent
                layer.enabled: true
                Rectangle { anchors.fill: parent; color: Theme.solid }
                Item {
                    id: arts
                    anchors.fill: parent
                    visible: false
                    property int front: 0
                    readonly property string want: theatre.art
                    onWantChanged: { const next = slots.itemAt(1 - front); if (want && next) next.source = want }
                    Repeater {
                        id: slots
                        model: 2
                        Image {
                            required property int index
                            anchors.fill: parent
                            fillMode: Image.Stretch
                            sourceSize: Qt.size(10, 10)
                            smooth: true
                            asynchronous: true
                            Component.onCompleted: if (index === arts.front) source = arts.want
                            opacity: index === arts.front ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
                            onStatusChanged: if (status === Image.Ready && index !== arts.front && source == arts.want) arts.front = index
                        }
                    }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: arts
                    visible: theatre.art !== ""
                    blurEnabled: true; blurMax: 64; blur: 1
                    saturation: 0.35
                    brightness: -0.45
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.45) }
                        GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.1) }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.55) }
                    }
                }
                Rectangle { anchors.fill: parent; color: Theme.solid; opacity: 0.5 }
                }

                // Three columns, 26/48/26, each inset.
                readonly property real pad: 56
                readonly property real side: width * 0.26

                // ── Middle: a studio spectrum analyser. A dB scale and log frequency
                // grid, LED bars with peak holds, stereo meters and readouts.
                Item {
                    id: eqPanel
                    width: stage.width * 0.48 - stage.pad * 0.5; height: stage.height - 2.4 * stage.pad
                    anchors.centerIn: parent

                    component Label: Text {
                        font { family: Theme.mono; pointSize: 9 }
                        color: Theme.muted
                    }
                    component Readout: Row {
                        property string name
                        property string value
                        spacing: 8
                        Text { font { family: Theme.mono; pointSize: 10 } color: Theme.muted; text: parent.name }
                        Text { font { family: Theme.mono; pointSize: 10 } color: Theme.yellow; text: parent.value }
                    }

                    Heading {
                        id: eqHead
                        name: "SPECTRUM ANALYSER"
                        detail: theatre.playing ? theatre.bands + " bands · 20 Hz – 20 kHz · " + theatre.fps + " fps" : "paused"
                    }

                    // The plot: dB scale on the left, frequencies under it.
                    readonly property real scaleW: 44
                    readonly property real metersW: 96
                    Item {
                        id: plot
                        x: eqPanel.scaleW
                        anchors { top: eqHead.bottom; topMargin: 26; bottom: readouts.top; bottomMargin: 50 }
                        width: eqPanel.width - eqPanel.scaleW - eqPanel.metersW - 28

                        // Solid, so the bars' covers (below) can match it.
                        readonly property color ground: Qt.darker(Theme.solid, 1.25)
                        Rectangle { anchors.fill: parent; color: plot.ground; border.color: Theme.overlay; border.width: 1; radius: 4 }
                        // dB lines and labels, every 6 dB.
                        Repeater {
                            model: theatre.range / 6 + 1
                            Item {
                                required property int index
                                y: plot.height * index * 6 / theatre.range
                                width: plot.width
                                Rectangle { width: parent.width; height: 1; color: Theme.overlay; opacity: index % 2 ? 0.35 : 0.7 }
                                Label {
                                    anchors { right: parent.left; rightMargin: 8; verticalCenter: parent.top }
                                    text: index === 0 ? "0 dB" : "−" + index * 6
                                }
                            }
                        }
                        // Frequency lines and labels, at the usual decades.
                        Repeater {
                            model: [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]
                            Item {
                                required property var modelData
                                x: plot.width * theatre.across(modelData)
                                height: plot.height
                                Rectangle { width: 1; height: parent.height; color: Theme.overlay; opacity: [100, 1000, 10000].includes(modelData) ? 0.7 : 0.35 }
                                Label {
                                    anchors { top: parent.bottom; topMargin: 8; horizontalCenter: parent.left }
                                    text: modelData >= 1000 ? modelData / 1000 + "k" : modelData
                                }
                            }
                        }
                        Label { anchors { top: parent.bottom; topMargin: 26; horizontalCenter: parent.horizontalCenter } text: "FREQUENCY (Hz)" }

                        // The bars: one strip of LED segments drawn once into a texture and
                        // shown whole by every band, its unlit part covered in the plot's
                        // colour at 94%, so the dim LEDs show through. No clipping, so the
                        // scene batches: a frame moves only each band's cover and peak.
                        Item {
                            id: meters
                            anchors { fill: parent; margins: 6 }
                            readonly property int segs: 48
                            readonly property real gap: 2
                            readonly property real step: (height + gap) / segs
                            readonly property real bandW: width / theatre.bands
                            Column {
                                id: strip
                                width: Math.max(1, meters.bandW * 0.7); height: meters.height
                                spacing: meters.gap
                                Repeater {
                                    model: meters.segs
                                    Rectangle {
                                        required property int index
                                        width: strip.width; height: meters.step - meters.gap; radius: 1
                                        color: theatre.cool(1 - index / (meters.segs - 1)) // top down
                                    }
                                }
                            }
                            ShaderEffectSource {
                                id: stripTex
                                sourceItem: strip
                                hideSource: true
                                live: false
                                width: 0; height: 0
                                readonly property string size: strip.width + "x" + strip.height
                                onSizeChanged: Qt.callLater(scheduleUpdate)
                            }
                            Repeater {
                                model: theatre.bands
                                Item {
                                    id: band
                                    required property int index
                                    readonly property int lit: Math.round((theatre.eq[index] || 0) * meters.segs)
                                    readonly property int peak: Math.min(meters.segs, Math.round((theatre.peaks[index] || 0) * meters.segs))
                                    x: (index + 0.15) * meters.bandW; width: strip.width; height: meters.height
                                    ShaderEffect { anchors.fill: parent; property variant source: stripTex }
                                    Rectangle { // covers the unlit part, from the top down
                                        width: parent.width + 1; height: (meters.segs - band.lit) * meters.step
                                        color: plot.ground; opacity: 0.94
                                    }
                                    Rectangle { // the peak hold
                                        visible: band.peak > band.lit
                                        width: parent.width; height: 2
                                        y: parent.height - band.peak * meters.step
                                        color: Theme.red
                                        opacity: 0.9
                                    }
                                }
                            }
                        }
                    }

                    // Stereo meters: green, yellow, red, with peak holds and clip lights.
                    Row {
                        id: stereo
                        anchors { top: plot.top; bottom: plot.bottom; right: parent.right }
                        width: eqPanel.metersW
                        spacing: 10
                        Repeater {
                            model: [{ name: "L", level: theatre.left, peak: theatre.leftPeak },
                                    { name: "R", level: theatre.right, peak: theatre.rightPeak }]
                            Item {
                                required property var modelData
                                width: (stereo.width - 34) / 2; height: stereo.height
                                Rectangle { // clip light
                                    id: clipLight
                                    width: parent.width; height: 8; radius: 2
                                    color: modelData.peak > 0.985 ? Theme.red : Theme.surface
                                }
                                Item {
                                    id: bar
                                    anchors { top: clipLight.bottom; topMargin: 6; bottom: parent.bottom }
                                    width: parent.width
                                    Rectangle { anchors.fill: parent; radius: 2; color: Qt.rgba(0, 0, 0, 0.3); border.color: Theme.overlay; border.width: 1 }
                                    Item {
                                        anchors { bottom: parent.bottom; bottomMargin: 2; horizontalCenter: parent.horizontalCenter }
                                        width: parent.width - 4; height: (parent.height - 4) * modelData.level
                                        clip: true
                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width; height: bar.height - 4; radius: 1
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: Theme.red }
                                                GradientStop { position: 0.12; color: Theme.yellow }
                                                GradientStop { position: 0.3; color: Theme.green }
                                                GradientStop { position: 1; color: Qt.darker(Theme.green, 1.6) }
                                            }
                                        }
                                    }
                                    Rectangle { // peak hold
                                        x: 2; width: parent.width - 4; height: 2
                                        y: 2 + (parent.height - 4) * (1 - modelData.peak)
                                        color: Theme.bright
                                    }
                                }
                                Label {
                                    anchors { top: parent.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
                                    text: modelData.name
                                }
                            }
                        }
                        // The meters' dB scale.
                        Item {
                            width: 14; height: parent.height
                            Repeater {
                                model: theatre.range / 12 + 1
                                Label {
                                    required property int index
                                    y: 14 + (parent.height - 14) * index * 12 / theatre.range - height / 2
                                    text: index === 0 ? "0" : "−" + index * 12
                                }
                            }
                        }
                    }

                    // Readouts along the bottom, as a plug-in's status strip.
                    Rectangle {
                        id: readouts
                        anchors.bottom: parent.bottom
                        width: parent.width; height: 34; radius: 4
                        color: Qt.rgba(0, 0, 0, 0.25); border.color: Theme.overlay; border.width: 1
                        Row {
                            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 16 }
                            spacing: 36
                            Readout { name: "PEAK"; value: theatre.peakHz }
                            Readout { name: "L"; value: theatre.leftDb + " dB" }
                            Readout { name: "R"; value: theatre.rightDb + " dB" }
                            Readout { name: "BPM"; value: theatre.bpm ? String(theatre.bpm) : "—" }
                            Row {
                                spacing: 8
                                anchors.verticalCenter: parent.verticalCenter
                                Text { font { family: Theme.mono; pointSize: 10 } color: Theme.muted; text: "BEAT" }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 12; height: 12; radius: 6
                                    color: Theme.red; opacity: 0.15 + theatre.pulse * 0.85
                                }
                            }
                        }
                        Row {
                            anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 16 }
                            spacing: 36
                            Readout { name: "RANGE"; value: theatre.range + " dB" }
                            Readout { name: "RES"; value: (Math.log2(theatre.highHz / theatre.lowHz) / theatre.bands * 12).toFixed(2) + " st" }
                            Readout { name: "RATE"; value: theatre.fps + " fps" }
                        }
                    }
                }

                // ── Left: the cover as a record, turning while it plays, glowing with the bass
                Item {
                    id: disc
                    readonly property real r: Math.min(stage.height * 0.2, stage.side * 0.34)
                    width: r * 2; height: width
                    x: stage.side / 2 - width / 2
                    y: stage.pad * 1.6

                    Rectangle {
                        id: halo
                        anchors.centerIn: parent
                        width: disc.r * 2.5; height: width; radius: width / 2
                        color: Theme.purple
                        visible: false
                    }
                    Item { // blurred once and cached; the bass only fades and scales it
                        anchors.fill: halo
                        opacity: 0.15 + theatre.bass * 0.4 + theatre.pulse * 0.35
                        scale: 1 + theatre.bass * 0.08 + theatre.pulse * 0.06
                        layer.enabled: true
                        MultiEffect { anchors.fill: parent; source: halo; blurEnabled: true; blurMax: 64; blur: 1 }
                    }

                    Item {
                        id: cover
                        anchors.fill: parent
                        scale: 1 + theatre.bass * 0.025
                        Image {
                            id: coverArt
                            anchors.fill: parent
                            source: theatre.art
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(1024, 1024)
                            asynchronous: true
                            visible: false
                        }
                        Rectangle { id: round; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                        Rectangle { // no art: a plain record
                            anchors.fill: parent; radius: width / 2
                            color: Theme.surface
                            visible: coverArt.status !== Image.Ready
                        }
                        MultiEffect {
                            anchors.fill: parent
                            source: coverArt
                            visible: coverArt.status === Image.Ready
                            maskEnabled: true; maskSource: round
                            maskThresholdMin: 0.5; maskSpreadAtMin: 1
                            RotationAnimation on rotation {
                                from: 0; to: 360; duration: 40000; loops: Animation.Infinite
                                running: theatre.open
                                paused: running && !theatre.playing
                            }
                        }
                        // The record's edge and spindle.
                        Rectangle {
                            anchors.fill: parent; radius: width / 2
                            color: "transparent"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 2
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: disc.r * 0.07; height: width; radius: width / 2
                            color: Theme.solid
                            border.color: Theme.overlay; border.width: 2
                        }
                    }

                    // The tonearm: pivoted up and to the right, the stylus moving from
                    // the outer groove to the inner as the track plays. Paused, it
                    // lifts off to its rest; playing, it swings back down.
                    Item {
                        id: arm
                        readonly property real r: disc.r
                        readonly property real len: r * 1.25          // pivot to stylus
                        readonly property real d: r * Math.hypot(1.15, 0.85)
                        readonly property real toward: Math.atan2(1.15, 0.85) * 180 / Math.PI
                        readonly property real rest: -6
                        // The rotation that sets the stylus on the groove of radius g.
                        function at(g) {
                            const c = (d * d + len * len - g * g) / (2 * d * len);
                            return toward - Math.acos(Math.max(-1, Math.min(1, c))) * 180 / Math.PI;
                        }
                        readonly property real frac: theatre.length > 0 ? Math.min(1, theatre.pos / theatre.length) : 0
                        property real down: theatre.playing ? 1 : 0
                        Behavior on down { NumberAnimation { duration: 1400; easing.type: Easing.InOutCubic } }
                        x: disc.width / 2 + r * 1.15; y: disc.height / 2 - r * 0.85
                        rotation: rest + (at(r * (0.93 - 0.45 * frac)) - rest) * down

                        Item { // drawn once and cached with its shadow, which grows as it lifts
                            x: -width / 2; y: -arm.r * 0.4
                            width: arm.r * 0.6; height: arm.len + arm.r * 0.55
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true; shadowColor: "black"; shadowOpacity: 0.7
                                shadowBlur: 0.4 + (1 - arm.down) * 0.3
                                shadowHorizontalOffset: 4 + (1 - arm.down) * 10
                                shadowVerticalOffset: 4 + (1 - arm.down) * 10
                            }
                            readonly property real px: width / 2
                            readonly property real py: arm.r * 0.4
                            Rectangle { // the counterweight
                                x: parent.px - width / 2; y: parent.py - arm.r * 0.34
                                width: arm.r * 0.15; height: arm.r * 0.2; radius: 4
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: Theme.muted }
                                    GradientStop { position: 0.45; color: Theme.bright }
                                    GradientStop { position: 1; color: Theme.dim }
                                }
                            }
                            Rectangle { // the base
                                x: parent.px - width / 2; y: parent.py - height / 2
                                width: arm.r * 0.22; height: width; radius: width / 2
                                color: Theme.solid; border.color: Theme.overlay; border.width: 3
                            }
                            Rectangle { // the tube
                                x: parent.px - width / 2; y: parent.py - arm.r * 0.14
                                width: Math.max(5, arm.r * 0.03); height: arm.len * 0.86 + arm.r * 0.14
                                radius: width / 2
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: Theme.muted }
                                    GradientStop { position: 0.4; color: Theme.bright }
                                    GradientStop { position: 1; color: Theme.dim }
                                }
                            }
                            Rectangle { // the headshell, angled in, the stylus at its tip
                                x: parent.px - width / 2; y: parent.py + arm.len * 0.84
                                width: arm.r * 0.08; height: arm.len * 0.17; radius: 3
                                rotation: -18; transformOrigin: Item.Top
                                color: Theme.overlay; border.color: Theme.muted; border.width: 1
                                Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } width: 3; height: 8; color: Theme.red }
                            }
                            Rectangle { // the bearing cap
                                x: parent.px - width / 2; y: parent.py - height / 2
                                width: arm.r * 0.09; height: width; radius: width / 2
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Theme.bright }
                                    GradientStop { position: 1; color: Theme.muted }
                                }
                            }
                        }
                    }
                }

                // ── Bottom left: a pair of analogue VU meters in the McIntosh style:
                // dark glass, the scale glowing blue from behind, a cream needle
                // with a VU's ballistics. 0 VU sits 6 dB below the
                // top of the analyser's scale, where cava's auto-scaled music peaks.
                component Vu: Item {
                    id: vu
                    property string name
                    property real level      // 0-1 of the analyser's scale, smoothed
                    property real peak
                    readonly property real db: (level - 1) * theatre.range + 6
                    // Needle angle from upright, for a VU reading from -22 to +4.
                    function angle(d) {
                        const a = Math.pow(10, Math.max(-22, Math.min(4, d)) / 20);
                        return -48 + (a - 0.0794) / (1.5849 - 0.0794) * 96;
                    }
                    readonly property real px: width / 2
                    readonly property real py: height * 0.94
                    readonly property real reach: height * 0.68
                    Rectangle { // the bezel
                        anchors.fill: parent; radius: 12
                        color: Theme.solid; border.color: Theme.overlay; border.width: 2
                    }
                    Rectangle { // the face
                        id: face
                        anchors { fill: parent; margins: 10 }
                        radius: 6
                        clip: true
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.darker(Theme.solid, 1.4) }
                            GradientStop { position: 1; color: Qt.darker(Theme.solid, 2.2) }
                        }
                        // The backlight: a soft blue glow behind the scale, blurred once.
                        Rectangle {
                            id: glow
                            x: vu.px - face.x - width / 2; y: vu.py - face.y - vu.reach * 1.05
                            width: vu.reach * 1.8; height: vu.reach * 0.9; radius: height / 2
                            color: Theme.blue
                            visible: false
                        }
                        Item {
                            anchors.fill: glow
                            opacity: 0.32
                            layer.enabled: true
                            MultiEffect { anchors.fill: parent; source: glow; blurEnabled: true; blurMax: 64; blur: 1 }
                        }
                        Item { // the scale, glowing: drawn once, cached
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true; shadowColor: Theme.blue
                                shadowBlur: 0.5; shadowOpacity: 0.9
                                shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                            }
                        Item {
                            x: vu.px - face.x; y: vu.py - face.y
                            Shape { // the scale's arc, red from 0 VU up
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeColor: Theme.blue; strokeWidth: 1.5; fillColor: "transparent"
                                    PathAngleArc { radiusX: vu.reach - 4; radiusY: vu.reach - 4; startAngle: vu.angle(-22) - 90; sweepAngle: vu.angle(0) - vu.angle(-22) }
                                }
                                ShapePath {
                                    strokeColor: Theme.red; strokeWidth: 6; fillColor: "transparent"
                                    PathAngleArc { radiusX: vu.reach - 4; radiusY: vu.reach - 4; startAngle: vu.angle(0) - 90; sweepAngle: vu.angle(4) - vu.angle(0) }
                                }
                            }
                            Repeater {
                                model: [-20, -10, -7, -5, -3, -2, -1, 0, 1, 2, 3]
                                Item {
                                    required property var modelData
                                    rotation: vu.angle(modelData)
                                    Rectangle {
                                        x: -1; y: -vu.reach - 6; width: 2; height: [-20, -10, -5, 0, 3].includes(modelData) ? 14 : 9
                                        color: modelData > 0 ? Theme.red : Theme.blue
                                    }
                                    Text {
                                        x: -width / 2; y: -vu.reach - 30
                                        font { family: Theme.ui; weight: Font.DemiBold; pointSize: 10 }
                                        color: modelData > 0 ? Theme.red : Theme.blue
                                        text: Math.abs(modelData)
                                    }
                                }
                            }
                        }
                        Text {
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.3 }
                            font { family: Theme.ui; weight: Font.Light; pointSize: 22 }
                            color: Theme.blue
                            text: "VU"
                        }
                        Text {
                            anchors { left: parent.left; bottom: parent.bottom; margins: 10 }
                            font { family: Theme.mono; pointSize: 11 }
                            color: Theme.blue
                            text: vu.name
                        }
                        }
                        Item {
                            x: vu.px - face.x; y: vu.py - face.y
                            Rectangle { // the needle
                                antialiasing: true
                                x: -1.25; y: -height; width: 2.5; height: vu.reach + 14
                                color: Theme.bright
                                transformOrigin: Item.Bottom
                                rotation: vu.angle(vu.db)
                            }
                            Rectangle { x: -11; y: -11; width: 22; height: 22; radius: 11; color: Theme.overlay; border.color: Theme.dim; border.width: 1 }
                        }
                        Rectangle { // peak light
                            anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
                            width: 12; height: 12; radius: 6
                            color: vu.peak > 0.985 ? Theme.red : Qt.darker(Theme.red, 3)
                        }
                        Rectangle { // glass
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.08) }
                                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0) }
                            }
                        }
                    }
                }
                Row {
                    x: stage.pad; width: stage.side - 2 * stage.pad
                    y: stage.height - stage.pad - height
                    spacing: 24
                    readonly property real each: (width - spacing) / 2
                    height: each * 0.6
                    Vu { width: parent.each; height: parent.height; name: "L"; level: theatre.vuLeft; peak: theatre.leftPeak }
                    Vu { width: parent.each; height: parent.height; name: "R"; level: theatre.vuRight; peak: theatre.rightPeak }
                }

                // ── Under the record: the track and where it is
                Column {
                    width: stage.side - 2 * stage.pad
                    x: (stage.side - width) / 2
                    y: disc.y + disc.height + 36
                    spacing: 6
                    Text {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        font { family: Theme.ui; weight: Font.DemiBold; pointSize: 32 }
                        color: Theme.bright
                        text: theatre.player ? theatre.title : "Nothing playing"
                        textFormat: Text.PlainText
                    }
                    Text {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        font { family: Theme.ui; weight: Font.Light; pointSize: 22 }
                        color: Theme.fg
                        text: theatre.artist
                        textFormat: Text.PlainText
                        visible: text !== ""
                    }
                    Text {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        font { family: Theme.ui; pointSize: 13 }
                        color: Theme.muted
                        text: theatre.album
                        textFormat: Text.PlainText
                        visible: text !== ""
                    }
                    Item { width: 1; height: 10 }
                    Rectangle { // the signal badge
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: theatre.source !== ""
                        width: badge.width + 28; height: badge.height + 12; radius: height / 2
                        color: Qt.rgba(0, 0, 0, 0.3); border.color: Theme.overlay; border.width: 1
                        Text {
                            id: badge
                            anchors.centerIn: parent
                            font { family: Theme.mono; pointSize: 10; letterSpacing: 1 }
                            color: Theme.aqua
                            text: theatre.source
                        }
                    }
                    Item { width: 1; height: 14 }
                    Item { // progress: a thin rule, the played part brighter, gliding
                        id: progress
                        visible: theatre.length > 0
                        width: parent.width * 0.7; height: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                        readonly property real frac: theatre.length > 0 ? Math.min(1, theatre.pos / theatre.length) : 0
                        Text {
                            anchors { right: parent.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            font { family: Theme.mono; pointSize: 11 }
                            color: Theme.muted; text: theatre.mmss(theatre.pos)
                        }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: Theme.overlay }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * progress.frac; height: 4; radius: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.purple }
                                GradientStop { position: 1; color: Theme.red }
                            }
                        }
                        Rectangle {
                            x: parent.width * progress.frac - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10; height: 10; radius: 5
                            color: theatre.playing ? Theme.yellow : Theme.muted
                        }
                        Text {
                            anchors { left: parent.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                            font { family: Theme.mono; pointSize: 11 }
                            color: Theme.muted; text: theatre.mmss(theatre.length)
                        }
                    }
                }

                // ── Bottom right: a triggered oscilloscope, in the VU meters' dress.
                component Face: Rectangle {
                    default property alias content: inner.data
                    property string name
                    radius: 12; color: Theme.solid; border.color: Theme.overlay; border.width: 2
                    Rectangle {
                        id: inner
                        anchors { fill: parent; margins: 10 }
                        radius: 6; clip: true
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.darker(Theme.solid, 1.4) }
                            GradientStop { position: 1; color: Qt.darker(Theme.solid, 2.2) }
                        }
                    }
                    Text {
                        anchors { left: inner.left; bottom: inner.bottom; margins: 10 }
                        font { family: Theme.mono; pointSize: 9; letterSpacing: 1 }
                        color: Theme.blue
                        text: parent.name
                    }
                    Rectangle { // glass
                        anchors.fill: inner; radius: 6
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.08) }
                            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0) }
                        }
                    }
                }
                Item {
                    id: scopes
                    x: stage.width - stage.side + stage.pad; width: stage.side - 2 * stage.pad
                    height: (stage.side - 2 * stage.pad - 24) / 2 * 0.6 // as the VU meters
                    y: stage.height - stage.pad - height

                    Face {
                        id: osc
                        name: "OSCILLOSCOPE"
                        anchors.fill: parent
                        Repeater { // divisions
                            model: 9
                            Rectangle { required property int index; x: parent.width * (index + 1) / 10; width: 1; height: parent.height; color: Qt.alpha(Theme.blue, 0.15) }
                        }
                        Repeater {
                            model: 3
                            Rectangle { required property int index; y: parent.height * (index + 1) / 4; width: parent.width; height: 1; color: Qt.alpha(Theme.blue, index === 1 ? 0.4 : 0.15) }
                        }
                        Canvas {
                            id: oscTrace
                            anchors.fill: parent
                            property real sp: 0.05
                            onPaint: {
                                const ctx = getContext("2d"), buf = theatre.oscBuf, n = 1024, h = height;
                                ctx.globalCompositeOperation = "destination-out";
                                ctx.fillStyle = "rgba(0,0,0,0.45)"; ctx.fillRect(0, 0, width, h);
                                ctx.globalCompositeOperation = "source-over";
                                if (buf.length < 2 * n || !theatre.scopeLive) return;
                                // Triggered on a rising zero crossing, so the wave stands still.
                                let t = 1;
                                while (t < n && !(buf[t - 1] < 0 && buf[t] >= 0)) t++;
                                let pk = 0;
                                for (let i = t; i < t + n; i++) pk = Math.max(pk, Math.abs(buf[i]));
                                sp = Math.max(0.02, pk, sp * 0.995);
                                const s = h * 0.42 / sp, col = Theme.aqua;
                                ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.9); ctx.lineWidth = 1.6;
                                ctx.beginPath();
                                for (let j = 0; j < n; j++) {
                                    const x = j / (n - 1) * width, y = h / 2 - buf[t + j] * s;
                                    if (j) ctx.lineTo(x, y); else ctx.moveTo(x, y);
                                }
                                ctx.stroke();
                            }
                        }
                    }
                    Connections {
                        target: theatre
                        function onScopeFrame() { oscTrace.requestPaint() }
                    }
                }

                // ── Right: lyrics, centred, the sung line bright, the rest fading with
                // distance. None found, the column stays empty.
                Item {
                    id: lyricsBox
                    visible: !!theatre.player
                    x: stage.width - stage.side + stage.pad / 2; width: stage.side - 1.5 * stage.pad
                    y: stage.pad * 2.4; height: scopes.y - stage.pad - y

                    // Padded by half its height top and bottom, so any line can sit in
                    // the middle; the scroll glides there.
                    Flickable {
                        id: lyrics
                        anchors.fill: parent
                        visible: theatre.lines.length > 0
                        interactive: false
                        clip: true
                        contentWidth: width
                        contentHeight: column.height
                        readonly property var line: theatre.synced && theatre.current >= 0 ? lines.itemAt(theatre.current) : null
                        contentY: theatre.synced
                            ? (line ? line.y + line.height / 2 - height / 2 : column.topPadding - height / 2)
                            : Math.max(0, contentHeight - height) * (theatre.length > 0 ? Math.min(1, theatre.pos / theatre.length) : 0)
                        Behavior on contentY { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                        Column {
                            id: column
                            width: lyrics.width
                            topPadding: lyrics.height / 2; bottomPadding: lyrics.height / 2
                            spacing: 20
                            Repeater {
                                id: lines
                                model: theatre.lines
                                Text {
                                    required property var modelData
                                    required property int index
                                    readonly property int away: theatre.synced && theatre.current >= 0 ? Math.abs(index - theatre.current) : 3
                                    readonly property bool sung: theatre.synced && index === theatre.current
                                    // Fades out over the outer third towards each edge.
                                    readonly property real edge: {
                                        const mid = y + height / 2 - lyrics.contentY - lyrics.height / 2;
                                        return Math.max(0, Math.min(1, (1 - Math.abs(mid) / (lyrics.height / 2)) / 0.35));
                                    }
                                    width: column.width
                                    wrapMode: Text.WordWrap
                                    horizontalAlignment: Text.AlignHCenter
                                    font { family: Theme.ui; weight: sung ? Font.DemiBold : Font.Normal; pointSize: 28 }
                                    text: modelData.text || "♪"
                                    textFormat: Text.PlainText
                                    color: sung ? Theme.bright : Theme.fg
                                    opacity: edge * (sung ? 1 : Math.max(0.2, 0.6 - away * 0.07))
                                    scale: sung ? 1 : 0.88
                                    transformOrigin: Item.Center
                                    Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 400 } }
                                }
                            }
                        }
                    }
                }

                // ── The time, top right, with the bar covered
                SystemClock { id: clock; precision: SystemClock.Minutes }
                Column {
                    anchors { right: parent.right; top: parent.top; margins: 48 }
                    Text {
                        anchors.right: parent.right
                        font { family: Theme.ui; weight: Font.Thin; pointSize: 44 }
                        color: Theme.fg; opacity: 0.8
                        text: Qt.formatTime(clock.date, "HH:mm")
                    }
                    Text {
                        anchors.right: parent.right
                        font { family: Theme.ui; weight: Font.Light; pointSize: 13 }
                        color: Theme.muted
                        text: Qt.formatDate(clock.date, "dddd d MMMM")
                    }
                }

                // ── The keys, quietly
                Text {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 24 }
                    font { family: Theme.mono; pointSize: 9 }
                    color: Theme.dim
                    text: "esc close   space play/pause   ← → skip"
                }
            }
        }
    }

    // ── The new-track card, top centre on the focused monitor, under the bar.
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            readonly property bool here: Quickshell.screens.length === 1 || modelData.name === Hypr.monitor
            visible: here && (theatre.toast || card.opacity > 0)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-toast"
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            margins.top: Theme.barHeight + 14
            implicitWidth: 640; implicitHeight: 140
            color: "transparent"
            mask: Region {}

            Rectangle {
                id: card
                x: 12; width: parent.width - 24; height: 116
                y: theatre.toast ? 8 : -20
                opacity: theatre.toast ? 1 : 0
                Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 320 } }
                radius: 16
                color: Qt.alpha(Theme.solid, 0.94); border.color: Theme.overlay; border.width: 1
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowOpacity: 0.6; shadowBlur: 0.6; shadowVerticalOffset: 4 }

                Image {
                    id: toastArt
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    width: 88; height: 88
                    source: theatre.art
                    sourceSize: Qt.size(176, 176)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Rectangle { id: toastRound; anchors.fill: toastArt; radius: 10; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: toastArt
                    source: toastArt
                    maskEnabled: true; maskSource: toastRound
                    maskThresholdMin: 0.5; maskSpreadAtMin: 1
                }
                Column {
                    anchors { left: toastArt.right; leftMargin: 18; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Text { font { family: Theme.mono; pointSize: 8; letterSpacing: 2 } color: Theme.aqua; text: "NOW PLAYING" }
                    Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; font { family: Theme.ui; weight: Font.DemiBold; pointSize: 16 } color: Theme.bright; text: theatre.title }
                    Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; font { family: Theme.ui; pointSize: 12 } color: Theme.fg; text: theatre.artist; visible: text !== "" }
                    Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; font { family: Theme.ui; pointSize: 10 } color: Theme.muted; text: theatre.album; visible: text !== "" }
                }
            }
        }
    }
}

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Left panel, system: the machine and the repos.
// Samples /proc ten times a second; gauges, bars and graphs glide between
// samples at the monitor's refresh rate. Numbers change twice a second,
// processes every 2 s, temperatures every 5 s, repos every minute.
PanelWindow {
    id: panel
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell-left"
    exclusionMode: ExclusionMode.Ignore // Zone.qml reserves its space
    anchors { top: true; bottom: true; left: true }
    margins { top: Theme.barZone + Theme.gapOuter; bottom: Theme.gapOuter; left: Theme.panelEdge }
    implicitWidth: Theme.panelWidth
    color: Theme.bg

    readonly property string home: Quickshell.env("HOME")
    readonly property string iface: "enp5s0"

    function col(c, s) { return "<font color='" + c + "'>" + s + "</font>" }
    function val(s) { return col(Theme.yellow, s) }
    function avg(a, n) {
        const s = a.slice(-n);
        return s.length ? s.reduce((x, y) => x + y, 0) / s.length : 0;
    }
    function push(a, v) { return a.concat([v]).slice(-640) }
    // Rates arrive in bursts: graph the average of the last 5 samples (half a second).
    function smooth(raw, hist) { return push(hist, avg(raw, 5)) }

    // ── Fast samples (10 a second) ──────────────────────────────────────────
    property var cpuPrev: []
    property var cores: []      // per-core %, 16 entries
    property real cpu: 0        // all cores, %
    property var cpuHist: []
    property real memUsed: 0; property real memTotal: 1
    property real swapUsed: 0; property real swapTotal: 0
    property var diskPrev: null
    property var readRaw: []; property var writeRaw: []
    property var readHist: []; property var writeHist: []
    property var netPrev: null
    property var downRaw: []; property var upRaw: []
    property var downHist: []; property var upHist: []

    Timer {
        interval: 100; running: !Hypr.paused; repeat: true; triggeredOnStart: true
        onTriggered: { stat.reload(); meminfo.reload(); diskstats.reload(); netdev.reload() }
    }
    FileView {
        id: stat; path: "/proc/stat"
        onLoaded: {
            const now = [];
            for (const l of text().split("\n")) {
                if (!l.startsWith("cpu")) break;
                const f = l.trim().split(/\s+/).slice(1).map(Number);
                const total = f.reduce((a, b) => a + b, 0);
                now.push([total - f[3] - f[4], total]); // busy: all but idle and iowait
            }
            if (panel.cpuPrev.length === now.length) {
                const pct = now.map((c, i) => {
                    const dt = c[1] - panel.cpuPrev[i][1];
                    return dt > 0 ? 100 * (c[0] - panel.cpuPrev[i][0]) / dt : 0;
                });
                panel.cpu = pct[0];
                panel.cores = pct.slice(1);
                panel.cpuHist = panel.push(panel.cpuHist, pct[0]);
            }
            panel.cpuPrev = now;
        }
    }
    FileView {
        id: meminfo; path: "/proc/meminfo"
        onLoaded: {
            const m = {};
            for (const l of text().split("\n")) {
                const p = l.split(/:\s+/);
                if (p.length === 2) m[p[0]] = parseInt(p[1]) * 1024;
            }
            panel.memTotal = m.MemTotal;
            panel.memUsed = m.MemTotal - m.MemAvailable;
            panel.swapTotal = m.SwapTotal;
            panel.swapUsed = m.SwapTotal - m.SwapFree;
        }
    }
    FileView {
        id: diskstats; path: "/proc/diskstats"
        onLoaded: {
            let r = 0, w = 0;
            for (const l of text().split("\n")) {
                const f = l.trim().split(/\s+/);
                if (/^(nvme\d+n\d+|sd[a-z]+)$/.test(f[2])) { r += +f[5] * 512; w += +f[9] * 512 }
            }
            const t = Date.now();
            if (panel.diskPrev) {
                const dt = (t - panel.diskPrev.t) / 1000;
                panel.readRaw = panel.push(panel.readRaw, (r - panel.diskPrev.r) / dt).slice(-5);
                panel.writeRaw = panel.push(panel.writeRaw, (w - panel.diskPrev.w) / dt).slice(-5);
                panel.readHist = panel.smooth(panel.readRaw, panel.readHist);
                panel.writeHist = panel.smooth(panel.writeRaw, panel.writeHist);
            }
            panel.diskPrev = { t: t, r: r, w: w };
        }
    }
    FileView {
        id: netdev; path: "/proc/net/dev"
        onLoaded: {
            const l = text().split("\n").find(l => l.trim().startsWith(panel.iface + ":"));
            if (!l) return;
            const f = l.split(":")[1].trim().split(/\s+/).map(Number);
            const t = Date.now();
            if (panel.netPrev) {
                const dt = (t - panel.netPrev.t) / 1000;
                panel.downRaw = panel.push(panel.downRaw, (f[0] - panel.netPrev.rx) / dt).slice(-5);
                panel.upRaw = panel.push(panel.upRaw, (f[8] - panel.netPrev.tx) / dt).slice(-5);
                panel.downHist = panel.smooth(panel.downRaw, panel.downHist);
                panel.upHist = panel.smooth(panel.upRaw, panel.upHist);
            }
            panel.netPrev = { t: t, rx: f[0], tx: f[8] };
        }
    }

    // The streams below are started again if they exit (a driver reset, a crash).
    Timer { id: gpuRestart; interval: 10000; onTriggered: gpuStream.running = Qt.binding(() => !Hypr.paused) }
    Timer { id: procRestart; interval: 10000; onTriggered: procStream.running = Qt.binding(() => !Hypr.paused) }

    // ── GPU: one nvidia-smi streaming every half second ─────────────────────
    property real gpu: 0
    property string gpuLine: ""
    property string gpuTemp: "?"
    Process {
        id: gpuStream
        running: !Hypr.paused
        onExited: gpuRestart.start()
        command: Theme.host.concat(["nvidia-smi", "--format=csv,noheader,nounits", "-lms", "500",
            "--query-gpu=utilization.gpu,clocks.gr,clocks.max.gr,memory.used,memory.total,power.draw,temperature.gpu"])
        stdout: SplitParser {
            onRead: line => {
                const [util, clock, maxClock, used, total, power, temp] = line.split(",").map(s => parseFloat(s));
                // Busy time alone reads high at idle, when the clock drops: weight it by the clock.
                panel.gpu = util * clock / maxClock;
                panel.gpuTemp = Math.round(temp);
                panel.gpuLine = "GPU memory " + panel.val((used / 1024).toFixed(1)) + " / " +
                    Math.round(total / 1024) + " GiB&nbsp;&nbsp;&nbsp;" + panel.col(Theme.muted, Math.round(power) + " W");
            }
        }
    }

    // ── Slow samples ────────────────────────────────────────────────────────
    property real homePct: 0
    property string homeLine: ""
    Process {
        id: df
        running: true
        command: ["df", "-B1", "--output=used,size,pcent", panel.home]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\n")[1].trim().split(/\s+/);
                panel.homeLine = Theme.bytes(+f[0]) + " / " + Theme.bytes(+f[1]);
                panel.homePct = parseInt(f[2]);
            }
        }
    }
    Timer { interval: 60000; running: !Hypr.paused; repeat: true; onTriggered: df.running = true }

    // Temperatures by sensor name, not hwmon number (which can change at boot).
    property var tempPaths: []
    property var temps: ["?", "?", "?", "?", "?"]
    Process {
        running: true
        command: ["sh", "-c", `
            t() { for h in /sys/class/hwmon/hwmon*; do
              [ "$(cat "$h/name")" = "$1" ] || continue
              [ -z "$3" ] || readlink -f "$h/device" | grep -q "$3" || continue
              for l in "$h"/temp*_label; do [ "$(cat "$l")" = "$2" ] && { echo "\${l%_label}_input"; return; }; done
            done; echo /nonexistent; }
            t k10temp Tctl; t nvme Composite nvme0; t nvme Composite nvme1; t asusec Chipset; t asusec Motherboard`]
        stdout: StdioCollector { onStreamFinished: { panel.tempPaths = text.trim().split("\n"); tempRead.running = true } }
    }
    Process {
        id: tempRead
        command: ["sh", "-c", 'for f; do cat "$f" 2>/dev/null || echo; done', "sh"].concat(panel.tempPaths)
        stdout: StdioCollector {
            onStreamFinished: panel.temps = text.split("\n").slice(0, 5).map(v => v ? Math.round(v / 1000) : "?")
        }
    }
    Timer { interval: 5000; running: !Hypr.paused; repeat: true; onTriggered: tempRead.running = panel.tempPaths.length > 0 }

    // Round trip to the router and to 1.1.1.1 every 4 s.
    property string latency: ""
    property var pingHist: []
    FileView { id: route; path: "/proc/net/route"; blockLoading: true }
    function gateway() {
        route.reload();
        const l = route.text().split("\n").find(l => l.split(/\s+/)[1] === "00000000");
        if (!l) return "";
        const h = l.split(/\s+/)[2];
        return [6, 4, 2, 0].map(i => parseInt(h.substr(i, 2), 16)).join(".");
    }
    Process {
        id: ping
        command: ["sh", "-c", `r() { v=$(ping -nqc1 -W1 "$1" 2>/dev/null | awk -F/ '/^rtt/ {printf "%.1f", $5}'); echo "\${v:--}"; }
            r "$1"; r 1.1.1.1`, "sh", panel.gateway()]
        stdout: StdioCollector {
            onStreamFinished: {
                const [gw, net] = text.trim().split("\n");
                panel.latency = "Latency&nbsp;&nbsp;&nbsp;router " + panel.col(Theme.green, gw) + " ms&nbsp;&nbsp;&nbsp;internet " +
                    panel.col(Theme.green, net) + " ms";
                panel.pingHist = panel.push(panel.pingHist, parseFloat(net) || 0);
            }
        }
    }
    Timer { interval: 4000; running: !Hypr.paused; repeat: true; triggeredOnStart: true; onTriggered: ping.running = true }

    // Processes: top measures each 2 s window; the first report (since boot) is
    // skipped. awk keeps the five busiest and the five largest of each report,
    // so Quickshell parses 10 lines, not the whole process list: that took
    // ~150 ms on this thread every 2 s, a visible hitch in every panel. top
    // shortens large sizes (1.9g) even with -e k; awk turns them back to KiB.
    property var procs: []
    property var mems: []
    property var cpuBuf: []
    property var memBuf: []
    Process {
        id: procStream
        running: !Hypr.paused
        onExited: procRestart.start()
        command: ["awk", `BEGIN {
            c = "top -b -d 2 -w 512 -e k -o %CPU"
            while ((c | getline l) > 0) {
                if (l ~ /^ *top - /) { if (n && runs >= 2) emit(); n = 0; runs++ }
                else if (l ~ /^ *[0-9]/) {
                    split(l, f, " "); n++; cpu[n] = f[9]; res[n] = kib(f[6]); nm[n] = f[12]
                    for (i = 13; i <= length(f); i++) nm[n] = nm[n] " " f[i]
                }
            }
        }
        function kib(s) { return s ~ /t$/ ? s * 1073741824 : s ~ /g$/ ? s * 1048576 : s ~ /m$/ ? s * 1024 : s + 0 }
        function emit(   i, j, best, used) {
            for (i = 1; i <= 5 && i <= n; i++) print "cpu\t" nm[i] "\t" cpu[i] "\t" res[i]
            for (j = 1; j <= 5 && j <= n; j++) {
                best = 0
                for (i = 1; i <= n; i++) if (!(i in used) && (!best || res[i] > res[best])) best = i
                used[best] = 1; print "mem\t" nm[best] "\t" cpu[best] "\t" res[best]
            }
            print "end"; fflush()
        }`]
        stdout: SplitParser {
            onRead: line => {
                const f = line.split("\t");
                if (f[0] === "end") {
                    panel.procs = panel.cpuBuf; panel.mems = panel.memBuf;
                    panel.cpuBuf = []; panel.memBuf = [];
                } else {
                    const p = { name: f[1], cpu: +f[2], res: +f[3] * 1024 };
                    if (f[0] === "cpu") panel.cpuBuf = panel.cpuBuf.concat([p]); else panel.memBuf = panel.memBuf.concat([p]);
                }
            }
        }
    }
    readonly property var topCpu: procs
    readonly property var topMem: mems

    // ~/repos at a glance: branch, uncommitted changes, unpushed commits, and
    // branches whose upstream is gone (merged and deleted on GitHub). No fetching.
    property var repos: []
    Process {
        id: repoScan
        running: true
        command: ["sh", "-c", `for g in "$HOME"/repos/*/*/.git; do r=\${g%/.git}; cd "$r" || continue
            printf '%s\\t%s\\t%s\\t%s\\t%s\\n' "\${r##*/}" "$(git branch --show-current 2>/dev/null)" \\
              "$(git status --porcelain 2>/dev/null | wc -l)" \\
              "$(git rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)" \\
              "$(git for-each-ref --format='%(upstream:track)' refs/heads | grep -c gone)"; done`]
        stdout: StdioCollector {
            onStreamFinished: panel.repos = text.trim().split("\n").filter(l => l).map(l => {
                const [name, branch, changes, ahead, gone] = l.split("\t");
                let s = [];
                if (+changes) s.push(panel.col(Theme.yellow, Theme.glyph(0x25CF) + changes));
                if (+ahead) s.push(panel.col(Theme.purple, Theme.glyph(0x2191) + ahead));
                if (+gone) s.push(panel.col(Theme.muted, gone + " gone"));
                return { name: name, branch: branch, status: s.length ? s.join(" ") : panel.col(Theme.green, Theme.glyph(0x2713)) };
            })
        }
    }
    Timer { interval: 60000; running: !Hypr.paused; repeat: true; onTriggered: repoScan.running = true }

    FileView { id: uptimeFile; path: "/proc/uptime" }
    FileView { id: osRelease; path: Theme.host.length ? "/run/host/etc/os-release" : "/etc/os-release" }
    readonly property string osName: {
        const t = osRelease.text(), get = k => ((t.match(new RegExp("^" + k + "=\"?([^\"\\n]*)", "m")) || [])[1] || "");
        return get("VARIANT") + " " + get("VERSION_ID");
    }

    // ── What the text shows, twice a second ─────────────────────────────────
    property string cpuText: "0"
    property string uptime: ""
    property var readNow: 0; property var writeNow: 0; property var downNow: 0; property var upNow: 0
    Timer {
        interval: 500; running: !Hypr.paused; repeat: true; triggeredOnStart: true
        onTriggered: {
            panel.cpuText = Math.round(panel.avg(panel.cpuHist, 5));
            panel.readNow = panel.avg(panel.readRaw, 5); panel.writeNow = panel.avg(panel.writeRaw, 5);
            panel.downNow = panel.avg(panel.downRaw, 5); panel.upNow = panel.avg(panel.upRaw, 5);
            uptimeFile.reload();
            const s = Math.floor(parseFloat(uptimeFile.text())), d = Math.floor(s / 86400),
                h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
            panel.uptime = d ? d + "d " + h + "h" : h ? h + "h " + m + "m" : m + "m " + s % 60 + "s";
        }
    }

    // ── Layout: inside a 28 px margin; the columns follow the panel's width ────
    readonly property real inner: width - 56
    readonly property real half: (inner - 10) / 2 // two columns, 10 px apart
    readonly property real col2: half + 10
    readonly property real gaugeWidth: Math.min(120, inner / 4 - 14)
    function gaugeX(i) { return i * (inner - gaugeWidth) / 3 }

    component T: Text {
        font { family: Theme.mono; pointSize: Theme.size }
        color: Theme.fg
        textFormat: Text.StyledText
    }
    component Bar: Rectangle {
        property real value
        property real shown: value
        Behavior on shown { NumberAnimation { duration: 100 } }
        width: panel.inner / 8 - 9; height: 5
        color: "transparent"
        border { color: Theme.purple; width: 1 }
        Rectangle {
            width: parent.width * Math.max(0, Math.min(100, parent.shown)) / 100
            height: parent.height
            color: Theme.purple
        }
    }
    component Spacer: Item { width: 1; property int h; height: h }

    Column {
        x: 28; y: 28; width: panel.inner

        Heading { name: "SYSTEM" }
        Item {
            width: parent.width; height: panel.gaugeWidth / 2 + 4
            Gauge { x: panel.gaugeX(0); width: panel.gaugeWidth; value: panel.cpu }
            Gauge { x: panel.gaugeX(1); width: panel.gaugeWidth; value: 100 * panel.memUsed / panel.memTotal }
            Gauge { x: panel.gaugeX(2); width: panel.gaugeWidth; value: panel.gpu }
            Gauge { x: panel.gaugeX(3); width: panel.gaugeWidth; value: panel.homePct }
        }
        Item {
            width: parent.width; height: gaugeLabel.height
            readonly property real mid: panel.gaugeWidth / 2
            T { id: gaugeLabel; x: panel.gaugeX(0) + parent.mid - width / 2; text: "CPU " + panel.val(panel.cpuText + "%") }
            T { x: panel.gaugeX(1) + parent.mid - width / 2; text: "MEM " + panel.val(Math.round(100 * panel.memUsed / panel.memTotal) + "%") }
            T { x: panel.gaugeX(2) + parent.mid - width / 2; text: "GPU " + panel.val(Math.round(panel.gpu) + "%") }
            T { x: panel.gaugeX(3) + parent.mid - width / 2; text: "HOME " + panel.val(panel.homePct + "%") }
        }
        Spacer { h: 10 }
        Repeater {
            model: 2
            Item {
                required property int index
                width: panel.inner; height: 19
                Repeater {
                    model: 8
                    Bar {
                        required property int index
                        x: index * (panel.inner + 9) / 8; y: 7
                        value: panel.cores[parent.index * 8 + index] || 0
                    }
                }
            }
        }
        Graph { width: panel.inner; height: 60; values: panel.cpuHist; max: 100 }
        Item {
            width: parent.width; height: memLine.height
            T { id: memLine; text: "Memory " + panel.val(Theme.bytes(panel.memUsed)) + " / " + Theme.bytes(panel.memTotal) }
            T { anchors.right: parent.right; text: "Swap " + panel.val(Theme.bytes(panel.swapUsed)) + " / " + Theme.bytes(panel.swapTotal) }
        }
        T { text: panel.gpuLine }

        Heading { name: "TEMPERATURES" }
        Repeater {
            model: [["CPU", 0, "GPU", -1], ["NVMe 0", 1, "NVMe 1", 2], ["Chipset", 3, "Board", 4]]
            Item {
                required property var modelData
                width: panel.inner; height: 19
                T { text: modelData[0] }
                T { x: 90; text: panel.val(panel.temps[modelData[1]] + Theme.glyph(0xB0)) }
                T { x: panel.col2; text: modelData[2] }
                T { x: panel.col2 + 90; text: panel.val((modelData[3] < 0 ? panel.gpuTemp : panel.temps[modelData[3]]) + Theme.glyph(0xB0)) }
            }
        }

        Heading { name: "DISK" }
        Item {
            width: parent.width; height: 19
            T { text: "Home" }
            T { anchors.right: parent.right; text: panel.homeLine }
        }
        Item {
            width: parent.width; height: 19
            T { text: panel.col(Theme.green, Theme.glyph(0xF0045)) + " read " + Theme.bytes(panel.readNow) }
            T { x: panel.col2; text: panel.col(Theme.yellow, Theme.glyph(0xF005D)) + " write " + Theme.bytes(panel.writeNow) }
        }
        Item {
            width: parent.width; height: 50
            Graph { width: panel.half; height: 50; values: panel.readHist; from: Theme.blue; to: Theme.green }
            Graph { x: panel.col2; width: panel.half; height: 50; values: panel.writeHist; from: Theme.purple; to: Theme.yellow }
        }

        Heading { name: "NETWORK"; detail: panel.iface }
        Item {
            width: parent.width; height: 19
            T { text: panel.col(Theme.green, Theme.glyph(0xF0045)) + " " + Theme.bytes(panel.downNow) }
            T { x: panel.col2; text: panel.col(Theme.yellow, Theme.glyph(0xF005D)) + " " + Theme.bytes(panel.upNow) }
        }
        Item {
            width: parent.width; height: 50
            Graph { width: panel.half; height: 50; values: panel.downHist; from: Theme.blue; to: Theme.green }
            Graph { x: panel.col2; width: panel.half; height: 50; values: panel.upHist; from: Theme.purple; to: Theme.yellow }
        }
        T { text: panel.latency }
        Graph { width: panel.inner; height: 40; values: panel.pingHist; from: Theme.aqua; to: Theme.blue }

        Heading { name: "PROCESSES" }
        Item {
            width: parent.width; height: 19
            T { color: Theme.muted; text: "CPU" }
            T { x: panel.col2; color: Theme.muted; text: "MEMORY" }
        }
        Repeater {
            model: 5
            Item {
                required property int index
                width: panel.inner; height: 19
                readonly property var c: panel.topCpu[index]
                readonly property var m: panel.topMem[index]
                T { width: panel.half - cpuPct.width - 14; elide: Text.ElideRight; textFormat: Text.PlainText; text: c ? c.name : "" }
                T { id: cpuPct; x: panel.half - width - 6; text: c ? panel.val((c.cpu / Math.max(1, panel.cores.length)).toFixed(1) + "%") : "" }
                T { x: panel.col2; width: panel.half - memSize.width - 8; elide: Text.ElideRight; textFormat: Text.PlainText; text: m ? m.name : "" }
                T { id: memSize; anchors.right: parent.right; text: m ? panel.val(Theme.bytes(m.res)) : "" }
            }
        }

        Heading { name: "REPOS" }
        Repeater {
            model: panel.repos
            Item {
                required property var modelData
                width: panel.inner; height: 19
                T { text: modelData.name + " " + panel.col(Theme.muted, modelData.branch) }
                T { anchors.right: parent.right; text: modelData.status }
            }
        }
        Spacer { h: 14 }
        Item {
            width: parent.width; height: 19
            T { color: Theme.muted; text: "up " + panel.uptime }
            T { anchors.right: parent.right; color: Theme.muted; text: panel.osName }
        }
    }
}

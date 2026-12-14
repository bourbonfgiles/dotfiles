pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Hyprland's state, re-read with hyprctl whenever its event socket reports a
// change. Quickshell's own Hyprland module crashes on Hyprland 0.57's events.
Singleton {
    id: hypr
    property var workspaces: []  // hyprctl -j workspaces
    property var clients: []     // hyprctl -j clients
    property int active: 1       // the focused workspace's id
    // A fullscreen window (a game) hides the panels: they stop sampling.
    property bool paused: false
    property int refreshRate: 0  // the focused monitor's; 0 until known
    property string monitor: ""  // the focused monitor's name
    // The theatre (Theatre.qml) is open over everything: the wallpaper and the
    // right panel's visualiser stop.
    property bool theatre: false
    // A game is open (Proton or gamescope, not a launcher, or a window that says it's a game),
    // on any workspace: the wallpaper stops.
    property bool game: false
    // How much of each monitor's free area (inside the side panels) windows
    // cover, 0 to 1, by monitor name: the wallpaper slows or stops.
    property var cover: ({})

    function dispatch(lua) { Quickshell.execDetached(Theme.host.concat(["hyprctl", "dispatch", lua])) }

    // Title and focus events are frequent and change nothing shown here.
    Socket {
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket2.sock`
        connected: true
        parser: SplitParser {
            onRead: line => { if (!/^(windowtitle|activewindow|activelayout|submap|screencast|urgent)/.test(line)) settle.restart() }
        }
    }
    // A burst of events (a window opening) becomes one query; one arriving
    // mid-query queues another.
    property bool again: false
    Timer { id: settle; interval: 30; onTriggered: query.running ? hypr.again = true : query.running = true }
    Process {
        id: query
        running: true
        command: Theme.host.concat(["sh", "-c", `printf '{"workspaces":%s,"clients":%s,"active":%s,"monitors":%s}' \
            "$(hyprctl -j workspaces)" "$(hyprctl -j clients)" "$(hyprctl -j activeworkspace)" "$(hyprctl -j monitors)"`])
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    hypr.workspaces = s.workspaces;
                    hypr.clients = s.clients;
                    hypr.active = s.active.id;
                    hypr.paused = s.active.hasfullscreen === true;
                    hypr.refreshRate = Math.round(s.monitors.find(m => m.focused).refreshRate);
                    hypr.monitor = s.monitors.find(m => m.focused).name;
                    const shown = s.clients.filter(c => c.mapped && !c.hidden);
                    // Launchers (Battle.net) and untitled helper windows run under the same class.
                    hypr.game = shown.some(c => c.contentType === "game" || /^(steam_app_\d+|gamescope)$/.test(c.class)
                        && c.title !== "" && !/^(Battle\.net|Steam)$/.test(c.title));
                    const cover = {};
                    for (const m of s.monitors) {
                        const [l, t, r, b] = m.reserved;
                        const free = (m.width / m.scale - l - r) * (m.height / m.scale - t - b);
                        const on = [m.activeWorkspace.name, m.specialWorkspace.name];
                        const area = shown.filter(c => on.includes(c.workspace.name)).reduce((a, c) => a + c.size[0] * c.size[1], 0);
                        cover[m.name] = free > 0 ? Math.min(1, area / free) : 0;
                    }
                    hypr.cover = cover;
                } catch (e) {}
            }
        }
        onExited: if (hypr.again) { hypr.again = false; Qt.callLater(() => query.running = true) }
    }
}

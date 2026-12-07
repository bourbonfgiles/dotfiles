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
                } catch (e) {}
            }
        }
        onExited: if (hypr.again) { hypr.again = false; Qt.callLater(() => query.running = true) }
    }
}

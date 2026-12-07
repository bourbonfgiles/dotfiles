import Quickshell
import Quickshell.Io
import QtQuick

// The state of a bar item from one of ~/.local/bin/bar-*, which print
// {text, tooltip, class}. Run on start, every `interval` seconds (0: never),
// and after each act(), which runs the script with an argument (toggle...).
Item {
    id: script
    required property string name
    property int interval: 0
    property var out: ({ text: "", tooltip: "", class: "" })
    readonly property string path: `${Quickshell.env("HOME")}/.local/bin/${name}`

    function refresh() { if (!status.running) status.running = true }
    function act(arg) { action.command = Theme.host.concat([path, arg]); action.running = true }

    Process {
        id: status
        running: true
        command: Theme.host.concat([script.path])
        stdout: StdioCollector { onStreamFinished: { try { script.out = Object.assign({ text: "", tooltip: "", class: "" }, JSON.parse(text)) } catch (e) {} } }
    }
    Process { id: action; onExited: script.refresh() }
    Timer {
        interval: script.interval * 1000
        running: script.interval > 0 && !Hypr.paused
        repeat: true
        onTriggered: script.refresh()
    }
}

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import QtQuick

// The top bar: a frosted strip of chips over each side panel. Between them it is
// clear, takes no clicks and reserves nothing, so windows use the full height.
// Left: commands and workspaces, then the cluster. Right: audio and toggles,
// then the session. The date and time are on the right panel.
PanelWindow {
    id: bar
    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.layer: WlrLayer.Top
    anchors { top: true; left: true; right: true }
    margins { top: Theme.barMargin; left: Theme.panelEdge + Theme.gapOuter; right: Theme.panelEdge + Theme.gapOuter }
    implicitHeight: Theme.barHeight
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: leftStrip; Region { item: rightStrip } }
    color: "transparent"
    readonly property int stripWidth: Theme.panelWidth - 2 * Theme.gapOuter

    readonly property string bin: "$HOME/.local/bin/"
    function popout(args) { return bin + "hypr-dropdown " + args }
    readonly property string work: popout("--layout addmaster --layout 'mfact exact 0.26' work neovide flatpak run dev.neovide.neovide -- ghostty.sofka ghostty --class=ghostty.sofka --gtk-single-instance=false -e $SHELL -ic sofka -- ghostty.work ghostty --class=ghostty.work --gtk-single-instance=false -- ghostty.work ghostty --class=ghostty.work --gtk-single-instance=false")
    readonly property string calendar: popout("calendar org.gnome.Calendar flatpak run org.gnome.Calendar")

    // ── Left ──
    Pill {
        id: leftStrip
        anchors.left: parent.left
        width: bar.stripWidth

        Row {
            Chip {
                id: launcher
                text: Theme.glyph(0xf30a)
                color: Theme.accent
                size: 17
                tip: "Click: commands · Right-click: Albert"
                onClicked: commands.toggle()
                onRightClicked: Theme.run("albert toggle")
            }
            // Workspaces 1-3 always, others while they have windows; each
            // with an icon per window.
            Repeater {
                model: {
                    const ids = new Set([1, 2, 3]);
                    for (const w of Hypr.workspaces) if (w.id > 0 && w.windows > 0) ids.add(w.id);
                    return [...ids].sort((a, b) => a - b);
                }
                delegate: Chip {
                    required property int modelData
                    readonly property bool current: modelData === Hypr.active
                    text: Theme.glyph(current ? 0xf111 : 0xf10c) + Hypr.clients
                        .filter(c => c.workspace.id === modelData)
                        .map(c => " " + bar.icon(c.class)).join("")
                    color: current ? Theme.accent : Theme.dim
                    onClicked: Hypr.dispatch(`hl.dsp.focus({ workspace = ${modelData} })`)
                }
            }
        }

        Row {
            anchors.right: parent.right
            // Which cluster kubectl points at: green for k3d/kind, red otherwise.
            Chip {
                readonly property var out: kube.out
                text: out.text
                tip: out.tooltip
                color: out.class === "local" ? Theme.green : out.class === "remote" ? Theme.solid : Theme.dim
                fill: out.class === "remote" ? Theme.warn : "transparent"
                bold: out.class === "remote"
                onClicked: Theme.run(bar.work)
                Script { id: kube; name: "bar-kube"; interval: 5 }
            }
            // That cluster up or down, and its Flux objects Ready or failing.
            Chip {
                readonly property var out: flux.out
                text: out.text
                tip: out.tooltip
                color: out.class === "ok" ? Theme.aqua : out.class === "failing" ? Theme.warn : Theme.dim
                bold: out.class === "failing"
                onClicked: Theme.run(bar.bin + "zen-open https://flux.kube.internal/")
                Script { id: flux; name: "bar-flux"; interval: 30 }
            }
        }
    }

    // ── Right ──
    Pill {
        id: rightStrip
        anchors.right: parent.right
        width: bar.stripWidth

        Row {
            // Failed services, system and user: red, names in the tooltip.
            // Silverblue's systemd-remount-fs always fails, so it's left out.
            Chip {
                id: failed
                readonly property string ignored: "systemd-remount-fs.service"
                property var units: []
                text: units.length ? Theme.glyph(0xf071) + " " + units.length : ""
                tip: units.join("\n")
                color: Theme.warn
                bold: true
                Process {
                    id: failedCheck
                    command: Theme.host.concat(["sh", "-c",
                        "systemctl --failed --no-legend --plain; systemctl --user --failed --no-legend --plain"])
                    stdout: StdioCollector {
                        onStreamFinished: failed.units = text.split("\n").filter(l => l.trim())
                            .map(l => l.trim().split(/\s+/)[0]).filter(u => u !== failed.ignored)
                    }
                }
                Timer { interval: 10000; running: !Hypr.paused; repeat: true; triggeredOnStart: true; onTriggered: failedCheck.running = true }
                // Each system unit failure as it happens, from systemd's "unit
                // failed" journal message: a notification, so one that runs
                // again before you look is still in the history. User units
                // already notify through uwsm's fumon.service.
                Process {
                    id: failureWatch
                    running: true
                    command: Theme.host.concat(["journalctl", "--follow", "--lines=0", "--output=json",
                        "MESSAGE_ID=d9b373ed55a64feb8242e02dbe79a49c"])
                    stdout: SplitParser {
                        onRead: line => {
                            let e;
                            try { e = JSON.parse(line) } catch (err) { return }
                            const unit = e.UNIT;
                            if (!unit || e.USER_UNIT || unit === failed.ignored) return;
                            Quickshell.execDetached(Theme.host.concat(["notify-send", "--app-name=systemd",
                                "--icon=dialog-warning", unit + " failed", String(e.MESSAGE)]));
                            failedCheck.running = true;
                        }
                    }
                    onRunningChanged: if (!running) failureRestart.start()
                }
                Timer { id: failureRestart; interval: 5000; onTriggered: failureWatch.running = true }
            }

            PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
            // The one microphone: click mutes.
            Chip {
                readonly property var mic: Pipewire.defaultAudioSource
                text: mic ? Theme.glyph(mic.audio.muted ? 0xf131 : 0xf130) : ""
                color: mic && mic.audio.muted ? Theme.warn : Theme.purple
                tip: mic ? (mic.description || mic.name) + "\nClick: mute" : ""
                onClicked: mic.audio.muted = !mic.audio.muted
            }
            Chip {
                readonly property var sink: Pipewire.defaultAudioSink
                readonly property int level: sink ? Math.round(sink.audio.volume * 100) : 0
                text: !sink ? "" : sink.audio.muted ? Theme.glyph(0xeee8) + "  muted"
                    : Theme.glyph(level < 34 ? 0xf026 : level < 67 ? 0xf027 : 0xf028) + "  " + level + "%"
                color: sink && sink.audio.muted ? Theme.dim : Theme.purple
                tip: sink ? (sink.description || sink.name) + "\nClick: switch output · Right-click: mute · Scroll: volume" : ""
                onClicked: Theme.run(bar.bin + "audio-switch")
                onRightClicked: sink.audio.muted = !sink.audio.muted
                onScrolled: step => sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + step * 0.05))
            }
            // Night light (hyprsunset): click toggles, scroll warms or cools.
            Chip {
                text: sunset.out.text
                tip: sunset.out.tooltip
                color: sunset.out.class === "on" ? Theme.orange : Theme.dim
                onClicked: sunset.act("toggle")
                onScrolled: step => sunset.act(step > 0 ? "warmer" : "cooler")
                Script { id: sunset; name: "bar-sunset"; interval: 60 }
            }
            // Keeps hypridle from locking or blanking the screen while on.
            Chip {
                id: awake
                property bool on: false
                text: Theme.glyph(on ? 0xf0f4 : 0xf186)
                color: on ? Theme.yellow : Theme.dim
                tip: on ? "Staying awake" : "Idle lock on"
                onClicked: on = !on
                IdleInhibitor { window: bar; enabled: awake.on }
            }
            // mako's do-not-disturb mode; right-click dismisses everything.
            Chip {
                text: dnd.out.text
                tip: dnd.out.tooltip
                color: dnd.out.class === "on" ? Theme.warn : Theme.fg
                onClicked: dnd.act("toggle")
                onRightClicked: Theme.run("makoctl dismiss --all")
                Script { id: dnd; name: "bar-dnd"; interval: 30 }
            }
            // Notifications you may have missed: a count while there are unseen ones.
            Chip {
                id: missed
                text: Theme.glyph(0xf1da) + (history.unseen > 0 ? " " + history.unseen : "")
                color: history.unseen > 0 ? Theme.accent : Theme.dim
                tip: history.unseen > 0 ? `${history.unseen} new since you last looked` : "Notification history"
                onClicked: history.toggle()
            }
        }

        Row {
            anchors.right: parent.right
            // Tray icons: click activates, right-click for the app's menu.
            Repeater {
                model: SystemTray.items
                delegate: Item {
                    id: trayItem
                    required property SystemTrayItem modelData
                    implicitWidth: 30
                    implicitHeight: Theme.barHeight
                    IconImage {
                        anchors.centerIn: parent
                        source: trayItem.modelData.icon
                        implicitSize: 18
                    }
                    QsMenuAnchor {
                        id: trayMenu
                        menu: trayItem.modelData.menu
                        anchor { item: trayItem; edges: Edges.Bottom; gravity: Edges.Bottom }
                    }
                    MouseArea {
                        id: trayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => m.button === Qt.RightButton || trayItem.modelData.onlyMenu
                            ? trayMenu.open() : trayItem.modelData.activate()
                    }
                    Tip { item: trayItem; text: trayItem.modelData.tooltipTitle || trayItem.modelData.title || ""; shown: trayArea.containsMouse }
                }
            }
            // A staged OS image (reboot to apply), or uupd updating; hidden otherwise.
            Chip {
                text: os.out.text
                tip: os.out.tooltip
                color: os.out.class === "error" ? Theme.warn : Theme.yellow
                Script { id: os; name: "bar-os"; interval: 300 }
            }
            Chip {
                id: power
                text: Theme.glyph(0xf011)
                color: Theme.red
                tip: "Session"
                onClicked: session.toggle()
            }
        }
    }

    // ── Flyouts ──
    Menu {
        id: commands
        button: launcher
        hold: 4000
        items: [
            { header: "Apps" },
            { label: "Terminal and files (quake)", key: "Super+`", cmd: bar.popout("dropdown ghostty.dropdown ghostty --class=ghostty.dropdown --gtk-single-instance=false --background-opacity=0.86 -- ghostty.files ghostty --class=ghostty.files --gtk-single-instance=false --background-opacity=0.86 -e $SHELL -ic " + bar.bin + "files-term") },
            { label: "Browser (Zen)", key: "Super+B", cmd: bar.popout("zen app.zen_browser.zen flatpak run app.zen_browser.zen") },
            { label: "PDFs (Papers)", key: "Super+P", cmd: bar.popout("zen org.gnome.Papers flatpak run org.gnome.Papers") },
            { label: "Work (Neovide, sofka, terminals)", key: "Super+W", cmd: bar.work },
            { label: "Email (Aerion)", key: "Super+E", cmd: bar.popout("mail io.github.hkdb.Aerion flatpak run io.github.hkdb.Aerion") },
            { label: "Files", key: "Super+F", cmd: bar.popout("files org.gnome.Nautilus nautilus --new-window") },
            { label: "Music (Spotify)", key: "Super+S", cmd: bar.popout("spotify spotify flatpak run com.spotify.Client") },
            { label: "ONLYOFFICE", key: "Super+D", cmd: bar.popout("office org.onlyoffice.desktopeditors flatpak run org.onlyoffice.desktopeditors") },
            { label: "Calendar", key: "Super+C", cmd: bar.calendar },
            { label: "Messaging (Signal, WhatsApp)", key: "Super+M", cmd: bar.popout("messaging org.signal.Signal flatpak run org.signal.Signal -- com.rtosta.zapzap flatpak run com.rtosta.zapzap") },
            { label: "Gaming (Discord, Steam)", key: "Super+G", cmd: bar.popout("--on 3 gaming com.discordapp.Discord flatpak run com.discordapp.Discord -- steam steam") },
            { label: "Theatre (art, spectrum, lyrics)", key: "Super+A", cmd: "qs ipc call theatre toggle" },
            { label: "Launcher (Albert)", key: "Super+Space", cmd: "albert toggle" },
            { sep: true },
            { header: "Tools" },
            { label: "Screenshot to clipboard", key: "Print", cmd: "sleep 0.3; " + bar.bin + "screenshot" },
            { label: "Screenshot and save", key: "Shift+Print", cmd: "sleep 0.3; " + bar.bin + "screenshot save" },
            { label: "Colour picker", cmd: "sleep 0.3; hyprpicker -a" },
            { label: "Switch audio output", cmd: bar.bin + "audio-switch" },
            { label: "Do not disturb", cmd: bar.bin + "bar-dnd toggle" },
            { label: "Keybind cheat sheet", key: "Super+/", cmd: bar.popout("keys ghostty.keys ghostty --class=ghostty.keys --gtk-single-instance=false -e " + bar.bin + "hypr-keys") },
            { label: "Restart the bar and panels", cmd: "systemctl --user restart quickshell" },
            { sep: true },
            { header: "Theme" },
            { label: "Kanagawa Wave", cmd: bar.bin + "theme kanagawa-wave" },
            { label: "Kanagawa Dragon", cmd: bar.bin + "theme kanagawa-dragon" },
            { label: "Gruvbox Material", cmd: bar.bin + "theme gruvbox-material" }
        ]
    }
    History {
        id: history
        button: missed
    }
    Menu {
        id: session
        button: power
        implicitWidth: 220
        items: [
            { label: "Lock", key: "Super+L", cmd: "loginctl lock-session" },
            { label: "Log out", key: "Super+Shift+E", cmd: bar.bin + "hypr-exit --now" },
            { label: "Suspend", cmd: "systemctl suspend" },
            { label: "Restart", cmd: "systemctl reboot" },
            { label: "Power off", cmd: "systemctl poweroff" }
        ]
    }

    // A glyph per app on the workspace chips.
    function icon(cls) {
        const icons = {
            "app.zen_browser.zen": 0xf269, "neovide": 0xe62b, "org.gnome.Nautilus": 0xf07b,
            "spotify": 0xf1bc, "org.onlyoffice.desktopeditors": 0xf15c, "org.gnome.Calendar": 0xf073,
            "org.signal.Signal": 0xf0e6, "com.rtosta.zapzap": 0xf232,
            "com.discordapp.Discord": 0xf392, "steam": 0xf1b6, "org.gnome.Papers": 0xf1c1,
            "io.github.hkdb.Aerion": 0xf0e0
        };
        return Theme.glyph(cls.startsWith("ghostty") ? 0xf489 : icons[cls] ?? 0xf2d0);
    }
}

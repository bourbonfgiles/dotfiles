import Quickshell
import QtQuick
import qs.sc2

// The animated wallpaper, the top bar, the desktop panels either side (on the
// background layer, under windows), the space they reserve (Zone.qml) and the
// StarCraft II checkpoints right of the game window and its counters left of it;
// after a game, its report (sc2/, linked from ~/.local/share/sc2/quickshell).
// One set per screen, rebuilt when a screen comes back (HDMI <-> DP swap). The
// theatre (Super+A) over everything on the focused screen.
ShellRoot {
    Wallpaper {}
    Theatre {}
    Variants {
        model: Quickshell.screens

        Scope {
            required property var modelData
            Bar { screen: modelData }
            LeftPanel { screen: modelData }
            RightPanel { screen: modelData }
            Checkpoints { screen: modelData }
            Sc2Counters { screen: modelData }
            Sc2Report { screen: modelData }
            Zone { screen: modelData; side: "left" }
            Zone { screen: modelData; side: "right" }
        }
    }
}

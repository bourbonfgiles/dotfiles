import Quickshell
import QtQuick

// The animated wallpaper, the top bar, the desktop panels either side (on the
// background layer, under windows), the space they reserve (Zone.qml) and the
// StarCraft II checkpoints right of the game window (Checkpoints.qml) and its
// counters left of it (Sc2Counters.qml); after a game, its report (Sc2Report.qml).
// One set per screen, rebuilt when a screen comes back (HDMI <-> DP swap).
ShellRoot {
    Wallpaper {}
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

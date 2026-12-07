import Quickshell

// The animated wallpaper, the top bar, the desktop panels either side (on the
// background layer, under windows) and the space they reserve (Zone.qml).
ShellRoot {
    Wallpaper {}
    Bar {}
    LeftPanel {}
    RightPanel {}
    Zone { side: "left" }
    Zone { side: "right" }
}

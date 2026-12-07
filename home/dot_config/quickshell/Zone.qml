import Quickshell
import Quickshell.Wayland
import QtQuick

// An invisible strip that reserves space for a panel, so Hyprland tiles windows
// beside it. On the overlay layer, which Hyprland arranges last, so the panels'
// space doesn't also squeeze the bar (it would on any earlier layer).
PanelWindow {
    required property string side // "left" or "right"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-zone"
    anchors { top: true; bottom: true; left: side === "left"; right: side === "right" }
    implicitWidth: 1
    exclusiveZone: Theme.panelEdge + Theme.panelZone
    color: "transparent"
    mask: Region {}
}

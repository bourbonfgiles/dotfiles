import Quickshell
import QtQuick
import qs
import QtQuick.Shapes

// A StarCraft II icon: the game's own button art when it has been extracted
// from the local install into ~/.cache/sc2/icons (../README.md; never in
// this repo), else a silhouette drawn here on a 24 px grid. The checkpoint
// kinds (eco, scout, read, tech, done) are always drawn.
Item {
    id: icon
    property string name
    property color color
    property real size: 24
    property bool faded: false   // the game's art, dimmed (a "maybe")
    // Its name, for captions.
    readonly property string label: ({ voidray: "Void Ray", dt: "DT", robo: "Robo Facility", robobay: "Robo Bay", hellbat: "Hellbat", archives: "Templar Archives",
        broodlord: "Brood Lord", beacon: "Fleet Beacon", shrine: "Dark Shrine", battery: "Battery", warpgate: "Warp Gate", warpprism: "Warp Prism", speed: "Speed", eco: "Workers", cc: "CC", fusion: "Fusion Core",
        ebay: "Ebay", mine: "Widow Mine", bc: "BC", swarmhost: "Swarm Host", banenest: "Bane Nest", ht: "High Templar" })[name]
        || name.charAt(0).toUpperCase() + name.slice(1)
    implicitWidth: size; implicitHeight: size

    // Each icon is [silhouette, detail]: a filled shape, then strokes on top.
    readonly property var paths: ({
        hatch: ["M2 20 C2 13 5 9 8 8 L7 5 L10 7.5 C11 7 13 7 14 7.5 L17 5 L16 8 C19 9 22 13 22 20 Z", "M8 20 C8 16 16 16 16 20 M5 14 L7 15 M19 14 L17 15"],
        lair: ["M2 20 C2 12 5 8 8 7 L6 2 L10 6 C11 5.6 13 5.6 14 6 L18 2 L16 7 C19 8 22 12 22 20 Z", "M8 20 C8 16 16 16 16 20"],
        hive: ["M2 21 C2 13 4 10 7 9 L5 1 L9.5 8 L12 0.5 L14.5 8 L19 1 L17 9 C20 10 22 13 22 21 Z", "M8 21 C8 17 16 17 16 21"],
        pool: ["M2 15 C2 11 7 10 12 10 C17 10 22 11 22 15 C22 19 17 20 12 20 C7 20 2 19 2 15 Z", "M6 15 C9 13 15 13 18 15 M5 10 L4 6 M19 10 L20 6 M12 10 L12 5"],
        gas: ["M4 20 C4 12 8 9 12 9 C16 9 20 12 20 20 Z", "M10 9 L9 4 M14 9 L15 4 M12 9 L12 3"],
        evo: ["M3 21 C3 14 7 11 12 11 C17 11 21 14 21 21 Z", "M9 11 C9 7 15 7 15 3 M15 11 C15 7 9 7 9 3"],
        spore: ["M12 2 C16 2 18 5 18 8 C18 11 15 12 14 12 L15 22 L9 22 L10 12 C9 12 6 11 6 8 C6 5 8 2 12 2 Z", "M9 6 L15 6"],
        spine: ["M5 22 C5 18 8 17 10 17 L11 3 L13 3 L14 17 C16 17 19 18 19 22 Z", "M11 8 L8 6 M13 11 L16 9"],
        spire: ["M12 1 C14 6 16 14 18 22 L6 22 C8 14 10 6 12 1 Z", "M9 14 L15 14 M10 9 L14 9 M8 18 L16 18"],
        speed: ["M13 2 L5 13 L11 13 L10 22 L19 10 L13 10 Z", ""],
        drone: ["M8 8 C8 5 16 5 16 8 L16 14 C16 18 8 18 8 14 Z", "M8 10 L3 6 M16 10 L21 6 M10 18 L9 22 M14 18 L15 22"],
        ling: ["M3 15 C3 11 8 9 13 10 L18 7 L21 9 L18 12 C19 14 18 17 15 17 L6 17 C4 17 3 16 3 15 Z", "M6 17 L5 21 M15 17 L16 21 M13 10 L11 4 M16 9 L17 3"],
        queen: ["M12 2 L15 6 L14 9 C17 10 18 13 17 16 L19 22 L15 22 L13 17 L11 17 L9 22 L5 22 L7 16 C6 13 7 10 10 9 L9 6 Z", "M10 9 L5 4 M14 9 L19 4"],
        roach: ["M12 3 C17 3 19 8 19 13 C19 18 16 21 12 21 C8 21 5 18 5 13 C5 8 7 3 12 3 Z", "M12 6 L12 20 M5 10 L2 8 M19 10 L22 8 M5 15 L2 17 M19 15 L22 17 M9 4 L8 1 M15 4 L16 1"],
        ravager: ["M5 21 C5 15 7 12 10 11 L9 3 L13 2 L14 11 C17 12 19 15 19 21 Z", "M11 6 C14 4 17 5 19 3 M7 21 L5 23 M17 21 L19 23"],
        hydra: ["M12 2 C17 2 19 6 18 10 C17 13 14 13 13 15 L14 22 L10 22 L11 15 C10 13 7 13 6 10 C5 6 7 2 12 2 Z", "M10 6 L11 8 M14 6 L13 8"],
        lurker: ["M2 20 L5 12 L8 16 L11 8 L13 14 L16 6 L18 13 L22 20 Z", ""],
        overlord: ["M4 9 C4 3 20 3 20 9 C20 13 15 15 12 15 C9 15 4 13 4 9 Z", "M8 14 L7 21 M12 15 L12 22 M16 14 L17 21 M2 8 L4 9 M22 8 L20 9"],
        overseer: ["M6 11 C6 6 18 6 18 11 C18 14 15 16 12 16 C9 16 6 14 6 11 Z", "M12 6 L12 2 M9 3 L15 3 M9 16 L8 22 M15 16 L16 22 M12 9 L12 12"],
        corruptor: ["M12 2 C17 2 20 6 20 10 C20 14 16 16 12 16 C8 16 4 14 4 10 C4 6 7 2 12 2 Z", "M8 15 L6 22 M12 16 L12 22 M16 15 L18 22 M4 8 L1 5 M20 8 L23 5"],
        viper: ["M3 22 C9 19 6 11 11 8 C14 6 15 3 19 2 L22 5 L18 6 C16 9 14 10 13 12 C10 16 13 20 6 22 Z", ""],
        broodlord: ["M4 6 C4 1 20 1 20 6 C20 11 14 14 12 14 C10 14 4 11 4 6 Z", "M9 14 L8 22 M15 14 L16 22 M12 14 L12 19 M2 4 L4 6 M22 4 L20 6"],
        nexus: ["M12 1 L19 9 L12 17 L5 9 Z", "M3 21 C7 18 17 18 21 21 M12 17 L12 21"],
        pylon: ["M12 1 L17 9 L12 20 L7 9 Z", "M7 9 L17 9 M5 22 L19 22"],
        gateway: ["M3 22 L3 9 C3 2 21 2 21 9 L21 22 L16 22 L16 12 C16 8 8 8 8 12 L8 22 Z", ""],
        core: ["M3 22 L3 10 L21 10 L21 22 Z", "M12 10 L12 6 M8 6 C8 2 16 2 16 6 Z"],
        stargate: ["M12 2 C18 2 22 6 22 12 L22 22 L19 22 L19 12 C19 8 16 5 12 5 C8 5 5 8 5 12 L5 22 L2 22 L2 12 C2 6 6 2 12 2 Z", "M12 10 L13.5 13 L12 16 L10.5 13 Z"],
        twilight: ["M10 22 L10 10 L12 2 L14 10 L14 22 Z", "M7 7 C3 12 6 18 10 18 M17 7 C21 12 18 18 14 18"],
        forge: ["M2 7 L17 7 C17 10 20 10 22 10 L22 13 L15 13 L15 16 L18 21 L6 21 L9 16 L9 13 L2 13 Z", ""],
        robo: ["M3 22 L3 13 L21 13 L21 22 Z M7 13 C7 7 17 7 17 13 Z", "M12 7 L12 2 M3 17 L21 17"],
        robobay: ["M3 22 L3 11 L21 11 L21 22 Z", "M6 11 L6 6 L18 6 L18 11 M12 6 L12 2 M8 16 L16 16"],
        archives: ["M3 9 L12 2 L21 9 Z M5 10 L8 10 L8 21 L5 21 Z M10.5 10 L13.5 10 L13.5 21 L10.5 21 Z M16 10 L19 10 L19 21 L16 21 Z", "M3 22 L21 22"],
        shrine: ["M10 2 L14 2 L17 21 L7 21 Z", "M12 6 L12 12 M5 22 L19 22"],
        beacon: ["M10 22 L11 10 L13 10 L14 22 Z", "M7 8 C9 5 15 5 17 8 M4 5 C8 0 16 0 20 5 M12 10 L12 8"],
        cannon: ["M6 22 L18 22 L16 12 L8 12 Z", "M12 12 L12 3 M8 3 L16 3"],
        oracle: ["M2 12 L12 8 L22 12 L12 16 Z", "M12 4 L12 20"],
        phoenix: ["M12 3 L14 10 L22 16 L14 14 L12 21 L10 14 L2 16 L10 10 Z", ""],
        voidray: ["M12 3 L21 10 L12 21 L3 10 Z", "M3 10 L21 10 M12 3 L12 21"],
        carrier: ["M2 12 C4 7 9 5 14 6 L22 9 L22 15 L14 18 C9 19 4 17 2 12 Z", "M8 9 L8 15 M14 8 L14 16"],
        tempest: ["M12 2 L16 12 L12 22 L8 12 Z", "M3 7 L8 12 L3 17 M21 7 L16 12 L21 17"],
        stalker: ["M7 5 L17 5 L19 9 L12 12 L5 9 Z", "M7 9 L3 22 M10 11 L9 22 M14 11 L15 22 M17 9 L21 22"],
        zealot: ["M12 2 C14 2 15 4 14 6 L16 8 L15 15 L16 22 L13 22 L12 16 L11 22 L8 22 L9 15 L8 8 L10 6 C9 4 10 2 12 2 Z", "M8 10 L3 15 M16 10 L21 15"],
        dt: ["M12 2 L16 8 L15 22 L9 22 L8 8 Z", "M16 10 L21 3 M21 3 C17 2 14 4 13 7"],
        immortal: ["M6 6 L18 6 L19 13 L5 13 Z", "M7 13 L4 22 M17 13 L20 22 M2 9 C2 5 5 3 8 3"],
        colossus: ["M5 3 L19 3 L17 8 L7 8 Z", "M7 8 L3 22 M17 8 L21 22 M10 8 L9 22 M14 8 L15 22"],
        disruptor: ["M12 6 C15.3 6 18 8.7 18 12 C18 15.3 15.3 18 12 18 C8.7 18 6 15.3 6 12 C6 8.7 8.7 6 12 6 Z", "M12 1 L12 4 M12 20 L12 23 M1 12 L4 12 M20 12 L23 12"],
        storm: ["M12 2 L17 9 L16 22 L8 22 L7 9 Z", "M2 4 L6 9 L3 11 L7 16"],
        archon: ["M12 3 C17 3 21 7 21 12 C21 17 17 21 12 21 C7 21 3 17 3 12 C3 7 7 3 12 3 Z", "M12 8 C14.2 8 16 9.8 16 12 C16 14.2 14.2 16 12 16 C9.8 16 8 14.2 8 12 C8 9.8 9.8 8 12 8 Z"],
        blink: ["M14 6 L22 12 L14 18 Z", "M2 12 L12 12 M4 7 L8 7 M4 17 L8 17"],
        eco: ["M12 2 L18 8 L14 22 L10 22 L6 8 Z", "M6 8 L18 8"],
        scout: ["", "M2 12 C6 5 18 5 22 12 C18 19 6 19 2 12 Z M12 9 C13.7 9 15 10.3 15 12 C15 13.7 13.7 15 12 15 C10.3 15 9 13.7 9 12 C9 10.3 10.3 9 12 9 Z"],
        read: ["", "M12 3 L22 20 L2 20 Z M12 9 L12 14 M12 16.5 L12 17.5"],
        tech: ["", "M4 21 L4 9 L12 3 L20 9 L20 21 Z M10 21 L10 15 L14 15 L14 21"],
        done: ["", "M4 12 L10 18 L20 6"]
    })
    readonly property var drawing: paths[name] || paths.tech

    Image {
        id: art
        anchors.fill: parent
        source: ["", "or", "eco", "scout", "read", "tech", "done"].includes(icon.name) ? ""
            : `file://${Quickshell.env("HOME")}/.cache/sc2/icons/${({ hellbat: "hellion" })[icon.name] || icon.name}.png`
        sourceSize { width: 96; height: 96 }
        smooth: true; mipmap: true
        visible: status === Image.Ready
        opacity: icon.faded ? 0.5 : 1
    }
    Shape {
        visible: !art.visible
        width: 24; height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            strokeWidth: 1.4
            fillColor: Qt.alpha(icon.color, 0.45)
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.drawing[0] }
        }
        ShapePath {
            strokeColor: icon.color
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.drawing[1] }
        }
    }
}

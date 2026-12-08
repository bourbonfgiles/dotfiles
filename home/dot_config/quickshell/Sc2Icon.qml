import QtQuick
import QtQuick.Shapes

// A StarCraft II icon, drawn here (not Blizzard's art) on a 24 px grid and
// scaled to size: buildings, a few units, and the checkpoint kinds.
Item {
    id: icon
    property string name
    property color color
    property real size: 24
    // Its name, for captions.
    readonly property string label: ({ voidray: "Void Ray", dt: "DT", robobay: "Robo Bay", archives: "Archives",
        broodlord: "Brood Lord", beacon: "Beacon", speed: "Speed", eco: "Workers" })[name]
        || name.charAt(0).toUpperCase() + name.slice(1)
    implicitWidth: size; implicitHeight: size

    readonly property var paths: ({
        // Zerg
        hatch: "M3 20 C3 9 21 9 21 20 Z M8 20 C8 15 16 15 16 20",
        pool: "M3 15 C3 12 21 12 21 15 C21 19 3 19 3 15 Z M8 9 L8 6 M12 9 L12 3 M16 9 L16 6",
        gas: "M12 2 C16 8 18 11 18 15 C18 19 15 21 12 21 C9 21 6 19 6 15 C6 11 8 8 12 2 Z",
        speed: "M13 2 L5 13 L11 13 L10 22 L19 10 L13 10 Z",
        queen: "M4 18 L3 7 L8 11 L12 4 L16 11 L21 7 L20 18 Z M4 21 L20 21",
        roach: "M12 3 C17 3 19 8 19 13 C19 18 16 21 12 21 C8 21 5 18 5 13 C5 8 7 3 12 3 Z M12 3 L12 21 M5 11 L2 9 M19 11 L22 9 M5 16 L2 18 M19 16 L22 18",
        ravager: "M3 21 C5 7 17 6 20 16 M16 14 L20 17 L22 12",
        lair: "M3 20 C3 10 21 10 21 20 Z M8 12 L6 3 M16 12 L18 3",
        hive: "M2 21 C2 9 22 9 22 21 Z M7 11 L5 2 M12 9 L12 1 M17 11 L19 2",
        spire: "M12 2 L17 21 L7 21 Z M9.5 13 L14.5 13",
        hydra: "M9 21 C4 17 15 14 10 9 C8 6 11 2 15 3 L19 6 L14 7",
        evo: "M8 2 C17 8 7 16 16 22 M16 2 C7 8 17 16 8 22",
        spine: "M12 2 L12 15 M8 6 L12 2 L16 6 M4 21 C4 15 20 15 20 21 Z",
        spore: "M3 12 C3 4 21 4 21 12 Z M10 12 L9 21 L15 21 L14 12",
        overlord: "M4 10 C4 3 20 3 20 10 C20 14 4 14 4 10 Z M8 14 L7 21 M12 14 L12 22 M16 14 L17 21",
        // Protoss
        pylon: "M12 2 L18 10 L12 22 L6 10 Z M6 10 L18 10",
        nexus: "M12 2 L21 12 L12 22 L3 12 Z M12 8 L16 12 L12 16 L8 12 Z",
        gateway: "M4 21 L4 10 C4 3 20 3 20 10 L20 21 M9 21 L9 12 C9 8 15 8 15 12 L15 21",
        core: "M4 4 L20 4 L20 20 L4 20 Z M12 8 C14.2 8 16 9.8 16 12 C16 14.2 14.2 16 12 16 C9.8 16 8 14.2 8 12 C8 9.8 9.8 8 12 8 Z",
        stargate: "M12 2 L14.6 9.2 L22 9.5 L16.2 14.2 L18.2 21.5 L12 17.3 L5.8 21.5 L7.8 14.2 L2 9.5 L9.4 9.2 Z",
        twilight: "M16 2 C9 3 5 8 5 13 C5 18 9 22 16 22 C11 19 9 16 9 12 C9 8 11 5 16 2 Z",
        forge: "M2 7 L17 7 C17 10 20 10 22 10 L22 13 L15 13 L15 16 L18 21 L6 21 L9 16 L9 13 L2 13 Z",
        robo: "M12 2 L12 5 M12 19 L12 22 M2 12 L5 12 M19 12 L22 12 M5 5 L7 7 M17 17 L19 19 M19 5 L17 7 M5 19 L7 17 M12 7 C14.8 7 17 9.2 17 12 C17 14.8 14.8 17 12 17 C9.2 17 7 14.8 7 12 C7 9.2 9.2 7 12 7 Z",
        blink: "M2 12 L15 12 M11 7 L16 12 L11 17 M20 5 L20 19",
        oracle: "M2 12 L12 4 L22 12 L12 20 Z M12 8 L12 16",
        cannon: "M6 21 L18 21 L16 12 L8 12 Z M12 12 L12 3 M9 3 L15 3",
        // Protoss units and tech
        phoenix: "M2 7 L12 14 L22 7 M12 14 L12 22 M7 10.5 L5 18 M17 10.5 L19 18",
        voidray: "M4 6 L20 6 L12 17 Z M12 17 L12 23",
        stalker: "M8 3 L16 3 L18 10 L6 10 Z M7 10 L4 21 M10 10 L9 21 M14 10 L15 21 M17 10 L20 21",
        zealot: "M3 21 L13 3 M11 21 L21 3",
        dt: "M6 22 L18 2 M18 2 C10 2 5 7 5 13",
        immortal: "M12 2 L20 6 L20 14 L12 22 L4 14 L4 6 Z M12 7 L12 17",
        colossus: "M6 2 L18 2 L16 9 L8 9 Z M8 9 L4 22 M16 9 L20 22 M10 5.5 L14 5.5",
        disruptor: "M12 6 C15.3 6 18 8.7 18 12 C18 15.3 15.3 18 12 18 C8.7 18 6 15.3 6 12 C6 8.7 8.7 6 12 6 Z M12 1 L12 3.5 M12 20.5 L12 23 M1 12 L3.5 12 M20.5 12 L23 12",
        storm: "M5 10 C5 4 19 4 19 10 C22 10 22 15 19 15 L5 15 C2 15 2 10 5 10 Z M10 15 L8 22 M14 15 L12 22",
        archon: "M12 3 C17 3 21 7 21 12 C21 17 17 21 12 21 C7 21 3 17 3 12 C3 7 7 3 12 3 Z M12 8 C14.2 8 16 9.8 16 12 C16 14.2 14.2 16 12 16 C9.8 16 8 14.2 8 12 C8 9.8 9.8 8 12 8 Z",
        carrier: "M2 12 L8 5 L20 8 L22 12 L20 16 L8 19 Z M8 5 L8 19 M14 6.5 L14 17.5",
        tempest: "M2 12 L22 12 M6 6 L18 6 L22 12 L18 18 L6 18",
        robobay: "M3 21 L21 21 M5 21 L5 11 L19 11 L19 21 M9 11 L9 5 L15 5 L15 11",
        archives: "M4 21 L20 21 M6 21 L6 9 M18 21 L18 9 M3 9 L12 3 L21 9 Z M10 21 L10 13 M14 21 L14 13",
        shrine: "M10 2 L14 2 L17 21 L7 21 Z M12 7 L12 12",
        beacon: "M12 22 L12 11 M8 22 L16 22 M7 8 C9 5 15 5 17 8 M4 5 C8 0 16 0 20 5",
        // Zerg answers
        ling: "M4 21 L9 4 L11 12 M13 21 L18 4 L20 12",
        corruptor: "M12 2 C17 2 19 6 19 10 C19 13 16 15 12 15 C8 15 5 13 5 10 C5 6 7 2 12 2 Z M8 15 L6 22 M12 15 L12 22 M16 15 L18 22",
        viper: "M3 21 C10 19 6 10 12 8 C16 7 18 4 20 2 L22 7",
        broodlord: "M4 6 C4 1 20 1 20 6 C20 11 14 14 12 14 C10 14 4 11 4 6 Z M9 14 L8 22 M15 14 L16 22 M12 14 L12 19",
        overseer: "M3 9 C7 3 17 3 21 9 C17 15 7 15 3 9 Z M12 7 L12 11 M12 15 L12 22",
        drone: "M5 3 L12 10 L19 3 M12 10 L12 16 M7 22 L12 16 L17 22",
        lurker: "M2 20 L6 10 L10 20 L14 8 L18 20 L22 12",
        // Checkpoint kinds
        eco: "M12 2 L18 8 L14 22 L10 22 L6 8 Z M6 8 L18 8",
        scout: "M2 12 C6 5 18 5 22 12 C18 19 6 19 2 12 Z M12 9 C13.7 9 15 10.3 15 12 C15 13.7 13.7 15 12 15 C10.3 15 9 13.7 9 12 C9 10.3 10.3 9 12 9 Z",
        read: "M12 3 L22 20 L2 20 Z M12 9 L12 14 M12 16.5 L12 17.5",
        tech: "M4 21 L4 9 L12 3 L20 9 L20 21 Z M10 21 L10 15 L14 15 L14 21",
        done: "M4 12 L10 18 L20 6"
    })

    Shape {
        width: 24; height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.paths[icon.name] || icon.paths.tech }
        }
    }
}

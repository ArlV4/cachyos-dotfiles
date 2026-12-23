pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Fallback palette selaras dengan qs_colors.json Serpantinum aktif (dark Matugen)
    property color base: "#0d0e13"
    property color mantle: "#1a1b21"
    property color crust: "#121318"
    property color text: "#e3e2e9"
    property color subtext0: "#c6c6d0"
    property color subtext1: "#8f909a"
    property color surface0: "#1e1f25"
    property color surface1: "#292a2f"
    property color surface2: "#34343a"
    property color blue: "#b4c5ff"
    property color sapphire: "#334478"
    property color peach: "#e2bbdb"
    property color green: "#c1c5dd"
    property color red: "#ffb4ab"
    property color maroon: "#93000a"
    property color pink: "#5b3d58"

    readonly property color accent: blue
    readonly property color warning: peach
    readonly property color danger: red

    // Surface translucent elegan (ringan di AMD iGPU, tanpa shader blur berat)
    readonly property color pillBg: Qt.rgba(crust.r, crust.g, crust.b, 0.88)
    readonly property color pillBgExpanded: Qt.rgba(crust.r, crust.g, crust.b, 0.94)
    readonly property color cardBg: Qt.rgba(surface0.r, surface0.g, surface0.b, 0.85)
    readonly property color cardBgHover: Qt.rgba(surface1.r, surface1.g, surface1.b, 0.95)
    readonly property color borderSubtle: Qt.rgba(text.r, text.g, text.b, 0.12)
    readonly property color borderAccent: Qt.rgba(accent.r, accent.g, accent.b, 0.45)

    // Tipografi & radius selaras Serpantinum settings.json
    readonly property string fontFamily: "Adwaita Mono"
    readonly property int cornerRadius: 10
    readonly property int cardRadius: 8
    readonly property int expandedRadius: 16

    function _applyPalette(rawText) {
        if (!rawText || rawText.trim() === "") return;
        try {
            const p = JSON.parse(rawText);
            if (p.base) root.base = p.base;
            if (p.mantle) root.mantle = p.mantle;
            if (p.crust) root.crust = p.crust;
            if (p.text) root.text = p.text;
            if (p.subtext0) root.subtext0 = p.subtext0;
            if (p.subtext1) root.subtext1 = p.subtext1;
            if (p.surface0) root.surface0 = p.surface0;
            if (p.surface1) root.surface1 = p.surface1;
            if (p.surface2) root.surface2 = p.surface2;
            if (p.blue) root.blue = p.blue;
            if (p.sapphire) root.sapphire = p.sapphire;
            if (p.peach) root.peach = p.peach;
            if (p.green) root.green = p.green;
            if (p.red) root.red = p.red;
            if (p.maroon) root.maroon = p.maroon;
            if (p.pink) root.pink = p.pink;
        } catch (e) {
            console.warn("[custom-island] Theme parse warning:", e);
        }
    }

    FileView {
        id: serpColorsFile
        path: Config.serpColorsPath
        watchChanges: true
        onLoaded: {
            const content = typeof text === "function" ? text() : text;
            root._applyPalette(content);
        }
        onFileChanged: serpColorsFile.reload()
    }
}

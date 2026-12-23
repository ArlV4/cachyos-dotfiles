pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    // Posisi & offset aman dari bar/widget Serpantinum.
    // Default top-center dengan topOffset 48px (di bawah bar/widget Timer atas)
    // dan horizontalOffset -7px agar simetris di area kerja antara bar kiri (37px)
    // dan dock kanan (50px): (37 - 50) / 2 = -6.5px ≈ -7px.
    // Nilai position yang didukung: "top-right" | "top-center" | "top-left"
    readonly property string position: "top-center"
    readonly property int topOffset: 6
    readonly property int horizontalOffset: -7
    readonly property int rightOffset: 64
    readonly property int leftOffset: 48

    // Delay transisi state (ms)
    readonly property int hoverDelay: 180
    readonly property int collapseDelay: 400
    readonly property int batteryNoticeDuration: 15000
    readonly property int alertPulseDuration: 12000

    // Batas rak Shelf
    readonly property int maxShelfItems: 30
    readonly property int maxSnippetLength: 2000

    // Reminder defaults
    readonly property int focus202020Minutes: 20
    readonly property int break202020Seconds: 20
    readonly property var quickPresetsMinutes: [5, 10, 25, 45]
    readonly property int snoozeMinutes: 5

    // Battery contextual threshold
    readonly property int lowBatteryThreshold: 20

    // Dimensi visual pill tiap state (px) — selalu floating ringkas atau expanded
    readonly property int idleWidth: 96
    readonly property int idleHeight: 28

    readonly property int expandedWidth: 368
    readonly property int expandedHeight: 296
    readonly property int windowHeight: topOffset + expandedHeight + 16

    // Path XDG state (tanpa hardcode username)
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string xdgStateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
    readonly property string stateDir: xdgStateHome + "/custom-island"
    readonly property string shelfStatePath: stateDir + "/shelf.json"
    readonly property string serpColorsPath: xdgStateHome + "/serpantinum/qs_colors.json"
}

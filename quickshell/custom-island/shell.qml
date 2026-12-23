import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    IpcHandler {
        target: "custom-island"
        function toggle(): void {
            IslandState.toggleExpand();
        }
        function openShelf(): void {
            IslandState.openShelf();
        }
        function toggleTimer(): void {
            IslandState.toggleReminder();
        }
        function togglePin(): void {
            IslandState.togglePin();
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            visible: true
            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: Config.windowHeight
            color: "transparent"

            WlrLayershell.namespace: "custom-island"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            readonly property string st: IslandState.islandState
            readonly property bool isIdle: st === "IDLE"
            readonly property bool isExpanded: st === "EXPANDED" || st === "DRAG_OVER"

            // Dynamic input mask: area transparan di sekitar pill tetap click-through 100%
            mask: Region {
                x: Math.floor(pill.x)
                y: Math.floor(pill.y)
                width: Math.ceil(pill.width)
                height: Math.ceil(pill.height)
            }

            // Pill / Panel utama — selalu floating & terlihat
            Rectangle {
                id: pill
                anchors.right: Config.position === "top-right" ? parent.right : undefined
                anchors.rightMargin: Config.rightOffset
                anchors.left: Config.position === "top-left" ? parent.left : undefined
                anchors.leftMargin: Config.leftOffset
                anchors.horizontalCenter: Config.position === "top-center" ? parent.horizontalCenter : undefined
                anchors.horizontalCenterOffset: Config.position === "top-center" ? Config.horizontalOffset : 0
                y: Config.topOffset
                width: win.isExpanded ? Config.expandedWidth : Config.idleWidth
                height: win.isExpanded ? Config.expandedHeight : Config.idleHeight
                radius: win.isExpanded ? Theme.expandedRadius : (height / 2)
                clip: true

                color: win.isExpanded ? Theme.pillBgExpanded : Theme.pillBg

                border.width: IslandState.dragActive ? 2 : 1
                border.color: {
                    if (IslandState.dragActive) return Theme.accent;
                    if (IslandState.alertPulse) return Theme.warning;
                    return Theme.borderSubtle;
                }

                // Pulse halus hanya saat reminder habis (berhenti otomatis)
                property real pulseVal: 0.0
                SequentialAnimation on pulseVal {
                    running: IslandState.alertPulse
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.0; duration: 550; easing.type: Easing.InOutSine }
                    onRunningChanged: {
                        if (!running) pill.pulseVal = 0.0;
                    }
                }

                // Transisi state ringan (OutCubic / OutQuint)
                Behavior on width {
                    NumberAnimation { duration: 210; easing.type: Easing.OutQuint }
                }
                Behavior on height {
                    NumberAnimation { duration: 210; easing.type: Easing.OutQuint }
                }
                Behavior on radius {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on color {
                    ColorAnimation { duration: 180 }
                }

                // Ring overlay tipis untuk alert pulse (zero blur shader)
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.warning
                    opacity: IslandState.alertPulse ? pill.pulseVal : 0
                    visible: IslandState.alertPulse
                }

                // Deteksi hover & drag tanpa memblokir tombol anak
                HoverHandler {
                    onHoveredChanged: {
                        if (hovered) IslandState.onPointerEntered();
                        else IslandState.onPointerExited();
                    }
                }

                DropArea {
                    anchors.fill: parent
                    onEntered: (drag) => {
                        if (drag.hasUrls || drag.hasText) {
                            drag.accept();
                            IslandState.setDragActive(true);
                        }
                    }
                    onExited: IslandState.setDragActive(false)
                    onDropped: (drop) => {
                        IslandState.addDrop(drop.urls, drop.text);
                        drop.acceptProposedAction();
                        IslandState.setDragActive(false);
                    }
                }

                // Klik pill untuk expand (hanya aktif saat tidak expanded)
                MouseArea {
                    anchors.fill: parent
                    enabled: !win.isExpanded
                    visible: enabled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        IslandState.clearAlertPulse();
                        IslandState.expand(IslandState.activeTab);
                    }
                }

                // === 1. IDLE VIEW (Jam HH:mm + dot aksen jika ada shelf/timer) ===
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: win.isIdle
                    opacity: win.isIdle ? 1.0 : 0.0

                    Text {
                        text: IslandState.timeText
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 3
                        visible: IslandState.hasAttentionDot
                        color: IslandState.alertPulse
                            ? Theme.warning
                            : (IslandState.reminderRunning ? Theme.green : Theme.accent)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // === 2. EXPANDED / DRAG_OVER VIEW (3 tab + pin + close) ===
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    visible: win.isExpanded
                    opacity: win.isExpanded ? 1.0 : 0.0

                    // Header tabs + Pin + Close
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Repeater {
                            model: [
                                { id: "shelf", label: "Shelf" + (IslandState.shelfItems.length > 0 ? " (" + IslandState.shelfItems.length + ")" : "") },
                                { id: "rest", label: "Rest" },
                                { id: "quick", label: "Quick" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: IslandState.activeTab === modelData.id

                                Layout.preferredHeight: 26
                                Layout.fillWidth: true
                                radius: 7
                                color: active
                                    ? Theme.sapphire
                                    : (tabMa.containsMouse ? Theme.surface1 : "transparent")
                                border.width: 1
                                border.color: active ? Theme.borderAccent : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: active ? Theme.accent : Theme.subtext0
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: active
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        IslandState.activeTab = modelData.id;
                                        IslandState.clearAlertPulse();
                                    }
                                }
                            }
                        }

                        // Tombol Pin panel
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 7
                            color: IslandState.pinned
                                ? Theme.sapphire
                                : (pinMa.containsMouse ? Theme.surface2 : Theme.surface0)
                            border.width: 1
                            border.color: IslandState.pinned ? Theme.borderAccent : Theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "P"
                                color: IslandState.pinned ? Theme.accent : Theme.subtext1
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                id: pinMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.togglePin()
                            }
                        }

                        // Tombol Collapse / Close
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 7
                            color: closeMa.containsMouse ? Theme.maroon : Theme.surface0
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: closeMa.containsMouse ? Theme.text : Theme.subtext1
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.collapse(true)
                            }
                        }
                    }

                    // Separator halus
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.borderSubtle
                    }

                    // Konten tab aktif
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ShelfTab {
                            anchors.fill: parent
                            visible: IslandState.activeTab === "shelf"
                        }

                        ReminderTab {
                            anchors.fill: parent
                            visible: IslandState.activeTab === "rest"
                        }

                        QuickTab {
                            anchors.fill: parent
                            visible: IslandState.activeTab === "quick"
                        }
                    }

                    // Footer mini: jam + toast feedback sementara
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 14

                        Text {
                            text: IslandState.statusToast !== ""
                                ? IslandState.statusToast
                                : (IslandState.timeText + " · " + IslandState.dateText)
                            color: IslandState.statusToast !== "" ? Theme.accent : Theme.subtext1
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: IslandState.pinned ? "PINNED" : (IslandState.islandState === "DRAG_OVER" ? "DROP" : "")
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                }
            }
        }
    }
}

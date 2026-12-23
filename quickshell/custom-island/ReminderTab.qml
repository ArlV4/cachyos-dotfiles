import QtQuick
import QtQuick.Layouts

Item {
    id: root

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Kartu tampilan timer utama
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 92
            radius: Theme.cardRadius
            color: Theme.cardBg
            border.width: 1
            border.color: IslandState.alertPulse
                ? Theme.warning
                : (IslandState.reminderPhase === "break" ? Theme.borderAccent : Theme.borderSubtle)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: {
                            if (IslandState.reminderMode === "202020") {
                                return IslandState.reminderPhase === "break"
                                    ? "20-20-20 · ISTIRAHAT MATA"
                                    : "20-20-20 · FOKUS";
                            }
                            return "CUSTOM COUNTDOWN";
                        }
                        color: IslandState.reminderPhase === "break" ? Theme.warning : Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: IslandState.reminderRunning ? "AKTIF" : (IslandState.alertPulse ? "SELESAI" : "SIAP")
                        color: IslandState.reminderRunning ? Theme.green : (IslandState.alertPulse ? Theme.warning : Theme.subtext1)
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: IslandState.reminderFormatted
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 30
                    font.bold: true
                }

                // Progress bar tipis tanpa shader berat
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: Theme.surface2

                    Rectangle {
                        width: parent.width * IslandState.reminderProgress
                        height: parent.height
                        radius: 2
                        color: IslandState.reminderPhase === "break" ? Theme.warning : Theme.accent
                    }
                }
            }
        }

        // Preset cepat: 20-20-20 + 5/10/25/45m
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: "PRESET"
                color: Theme.subtext1
                font.family: Theme.fontFamily
                font.pixelSize: 9
                font.bold: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: Theme.cardRadius
                    color: IslandState.reminderMode === "202020"
                        ? Theme.sapphire
                        : (p20Ma.containsMouse ? Theme.surface2 : Theme.cardBg)
                    border.width: 1
                    border.color: IslandState.reminderMode === "202020" ? Theme.borderAccent : Theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: "20-20-20"
                        color: IslandState.reminderMode === "202020" ? Theme.accent : Theme.subtext0
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: IslandState.reminderMode === "202020"
                    }

                    MouseArea {
                        id: p20Ma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: IslandState.setPreset202020()
                    }
                }

                Repeater {
                    model: Config.quickPresetsMinutes

                    delegate: Rectangle {
                        required property int modelData
                        readonly property bool isSelected: IslandState.reminderMode === "custom"
                            && IslandState.reminderTotalSec === modelData * 60

                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 28
                        radius: Theme.cardRadius
                        color: isSelected
                            ? Theme.sapphire
                            : (presetMa.containsMouse ? Theme.surface2 : Theme.cardBg)
                        border.width: 1
                        border.color: isSelected ? Theme.borderAccent : Theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: modelData + "m"
                            color: isSelected ? Theme.accent : Theme.subtext0
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: isSelected
                        }

                        MouseArea {
                            id: presetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: IslandState.setCustomMinutes(modelData)
                        }
                    }
                }
            }
        }

        // Kontrol: Start/Pause, Snooze +5m, Reset
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: Theme.cardRadius
                color: IslandState.reminderRunning
                    ? (startMa.containsMouse ? Theme.surface2 : Theme.cardBg)
                    : (startMa.containsMouse ? Theme.accent : Theme.sapphire)
                border.width: 1
                border.color: IslandState.reminderRunning ? Theme.borderSubtle : Theme.borderAccent

                Text {
                    anchors.centerIn: parent
                    text: IslandState.reminderRunning ? "Pause" : "Start"
                    color: (!IslandState.reminderRunning && startMa.containsMouse) ? Theme.crust : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                }

                MouseArea {
                    id: startMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: IslandState.toggleReminder()
                }
            }

            Rectangle {
                Layout.preferredWidth: 82
                Layout.preferredHeight: 34
                radius: Theme.cardRadius
                color: snoozeMa.containsMouse ? Theme.surface2 : Theme.cardBg
                border.width: 1
                border.color: Theme.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "+5m"
                    color: Theme.subtext0
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: snoozeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: IslandState.snoozeReminder()
                }
            }

            Rectangle {
                Layout.preferredWidth: 68
                Layout.preferredHeight: 34
                radius: Theme.cardRadius
                color: resetMa.containsMouse ? Theme.surface2 : Theme.cardBg
                border.width: 1
                border.color: Theme.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "Reset"
                    color: resetMa.containsMouse ? Theme.danger : Theme.subtext0
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: resetMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: IslandState.resetReminder()
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}

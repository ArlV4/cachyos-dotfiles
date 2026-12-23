import QtQuick
import QtQuick.Layouts

Item {
    id: root

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Media MPRIS — HANYA tampil jika ada media aktif
        Rectangle {
            visible: IslandState.hasActiveMedia
            Layout.fillWidth: true
            Layout.preferredHeight: 82
            radius: Theme.cardRadius
            color: Theme.cardBg
            border.width: 1
            border.color: IslandState.isMediaPlaying ? Theme.borderAccent : Theme.borderSubtle

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        color: IslandState.isMediaPlaying ? Theme.accent : Theme.subtext1
                    }

                    Text {
                        Layout.fillWidth: true
                        text: IslandState.mediaTitle !== "" ? IslandState.mediaTitle : "Media aktif"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                    }
                }

                Text {
                    visible: IslandState.mediaArtist !== ""
                    Layout.fillWidth: true
                    text: IslandState.mediaArtist
                    color: Theme.subtext1
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 26
                        radius: 6
                        color: prevMa.containsMouse ? Theme.surface2 : Theme.surface1
                        opacity: IslandState.canMediaPrev ? 1.0 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "⏮"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: prevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: IslandState.canMediaPrev
                            cursorShape: Qt.PointingHandCursor
                            onClicked: IslandState.mediaPrev()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 52
                        Layout.preferredHeight: 26
                        radius: 6
                        color: playMa.containsMouse ? Theme.accent : Theme.sapphire

                        Text {
                            anchors.centerIn: parent
                            text: IslandState.isMediaPlaying ? "⏸" : "▶"
                            color: playMa.containsMouse ? Theme.crust : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: playMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: IslandState.mediaToggle()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 26
                        radius: 6
                        color: nextMa.containsMouse ? Theme.surface2 : Theme.surface1
                        opacity: IslandState.canMediaNext ? 1.0 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "⏭"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: nextMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: IslandState.canMediaNext
                            cursorShape: Qt.PointingHandCursor
                            onClicked: IslandState.mediaNext()
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        // Status Baterai kontekstual: menonjol HANYA saat < 20% atau status charging berubah
        Rectangle {
            visible: IslandState.hasBattery
            Layout.fillWidth: true
            Layout.preferredHeight: IslandState.batteryProminent ? 54 : 36
            radius: Theme.cardRadius
            color: IslandState.isLowBattery
                ? Qt.rgba(Theme.maroon.r, Theme.maroon.g, Theme.maroon.b, 0.55)
                : (IslandState.batteryJustChanged ? Qt.rgba(Theme.sapphire.r, Theme.sapphire.g, Theme.sapphire.b, 0.55) : Theme.cardBg)
            border.width: 1
            border.color: IslandState.isLowBattery
                ? Theme.danger
                : (IslandState.batteryJustChanged ? Theme.borderAccent : Theme.borderSubtle)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: IslandState.isCharging ? "⚡" : (IslandState.isLowBattery ? "!" : "B")
                    color: IslandState.isLowBattery ? Theme.danger : (IslandState.isCharging ? Theme.accent : Theme.subtext1)
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: IslandState.isLowBattery
                            ? "Baterai rendah (" + IslandState.batteryPct + "%)"
                            : (IslandState.isCharging ? "Mengisi daya" : "Baterai")
                        color: IslandState.isLowBattery ? Theme.danger : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: IslandState.batteryProminent
                    }

                    Text {
                        visible: IslandState.batteryProminent
                        text: IslandState.isLowBattery
                            ? "Segera hubungkan charger"
                            : (IslandState.isCharging ? "Charger terhubung" : "Charger dilepas")
                        color: Theme.subtext0
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                    }
                }

                Text {
                    text: IslandState.batteryPct + "%"
                    color: IslandState.isLowBattery ? Theme.danger : Theme.subtext0
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: IslandState.batteryProminent
                }
            }
        }

        // Empty state kontekstual (tidak menduplikasi bar)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !IslandState.hasActiveMedia && !IslandState.batteryProminent

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 3

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Tidak ada media aktif"
                    color: Theme.subtext0
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Kontrol muncul otomatis saat play"
                    color: Theme.subtext1
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                }
            }
        }

        Item {
            Layout.fillHeight: true
            visible: IslandState.hasActiveMedia || IslandState.batteryProminent
        }
    }
}

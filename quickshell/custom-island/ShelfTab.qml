import QtQuick
import QtQuick.Layouts

Item {
    id: root

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Toolbar ringkas: Paste 1-klik + Clear Unpinned
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                id: pasteBtn
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: Theme.cardRadius
                color: pasteMa.containsMouse ? Theme.surface2 : Theme.cardBg
                border.width: 1
                border.color: pasteMa.containsMouse ? Theme.borderAccent : Theme.borderSubtle

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: "⎘"
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                    Text {
                        text: "Paste Clipboard"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: pasteMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: IslandState.pasteFromClipboard()
                }
            }

            Rectangle {
                id: clearBtn
                Layout.preferredWidth: 68
                Layout.preferredHeight: 28
                radius: Theme.cardRadius
                color: clearMa.containsMouse ? Theme.surface2 : Theme.cardBg
                border.width: 1
                border.color: Theme.borderSubtle
                opacity: IslandState.shelfItems.length > 0 ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: "Clear"
                    color: clearMa.containsMouse ? Theme.danger : Theme.subtext0
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: clearMa
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: IslandState.shelfItems.length > 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: IslandState.clearUnpinnedShelf()
                }
            }
        }

        // Daftar item di Shelf
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Empty state
            ColumnLayout {
                anchors.centerIn: parent
                visible: IslandState.shelfItems.length === 0
                spacing: 4

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: IslandState.dragActive ? "Lepas di sini untuk menyimpan" : "Shelf kosong"
                    color: IslandState.dragActive ? Theme.accent : Theme.subtext0
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: IslandState.dragActive
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Drop file/gambar/URL atau klik Paste"
                    color: Theme.subtext1
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            ListView {
                id: shelfList
                anchors.fill: parent
                visible: IslandState.shelfItems.length > 0
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: IslandState.shelfItems

                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool isFileKind: modelData.type === "file" || modelData.type === "image" || modelData.type === "folder"
                    readonly property bool canOpen: isFileKind || modelData.type === "url"

                    width: shelfList.width
                    height: 52
                    radius: Theme.cardRadius
                    color: cardHover.hovered ? Theme.cardBgHover : Theme.cardBg
                    border.width: 1
                    border.color: modelData.pinned ? Theme.borderAccent : Theme.borderSubtle

                    HoverHandler {
                        id: cardHover
                    }

                    // Proxy tak terlihat agar posisi card tidak pernah nyangkut saat drag Wayland
                    Item {
                        id: dragProxy
                        visible: false
                        width: 1
                        height: 1
                        Drag.active: dragMa.drag.active
                        Drag.dragType: Drag.Automatic
                        Drag.supportedActions: Qt.CopyAction
                        Drag.mimeData: {
                            if (card.isFileKind) {
                                const p = card.modelData.path || IslandState.fromFileUri(card.modelData.value);
                                const u = IslandState.toFileUri(p);
                                return {
                                    "text/uri-list": u + "\r\n",
                                    "text/plain": p
                                };
                            } else if (card.modelData.type === "url") {
                                return {
                                    "text/uri-list": card.modelData.value + "\r\n",
                                    "text/plain": card.modelData.value
                                };
                            }
                            return { "text/plain": card.modelData.value };
                        }
                    }

                    // Drag-out handle di area kiri (thumbnail + nama)
                    Item {
                        id: dragHandle
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: actionRow.left
                        anchors.leftMargin: 6
                        anchors.rightMargin: 4

                        RowLayout {
                            anchors.fill: parent
                            spacing: 8

                            // Thumbnail mini untuk gambar atau badge tipe
                            Rectangle {
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                radius: 6
                                color: Theme.surface2
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    visible: card.modelData.type === "image"
                                    source: card.modelData.type === "image"
                                        ? IslandState.toFileUri(card.modelData.path || card.modelData.value)
                                        : ""
                                    sourceSize: Qt.size(72, 72)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: card.modelData.type !== "image"
                                    text: {
                                        if (card.modelData.type === "folder") return "DIR";
                                        if (card.modelData.type === "file") return "FILE";
                                        if (card.modelData.type === "url") return "URL";
                                        return "TXT";
                                    }
                                    color: card.modelData.type === "url" ? Theme.accent : Theme.subtext0
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: card.modelData.name || card.modelData.value
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (card.modelData.pinned) {
                                            return "Pinned · " + card.modelData.type.toUpperCase();
                                        }
                                        return card.modelData.type.toUpperCase() + (card.isFileKind ? " · Drag / Copy" : "");
                                    }
                                    color: card.modelData.pinned ? Theme.accent : Theme.subtext1
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: dragMa
                            anchors.fill: parent
                            drag.target: dragProxy
                            cursorShape: Qt.OpenHandCursor
                            onDoubleClicked: {
                                if (card.canOpen) IslandState.openShelfItem(card.modelData);
                            }
                        }
                    }

                    // Aksi item: Copy File (fallback Wayland), Copy Path/Text, Open, Pin, Hapus
                    RowLayout {
                        id: actionRow
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: 6
                        spacing: 3

                        // Fallback wajib: 1-klik Copy File (wl-copy -t text/uri-list)
                        Rectangle {
                            visible: card.isFileKind
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 5
                            color: copyFileMa.containsMouse ? Theme.sapphire : Theme.surface1
                            border.width: 1
                            border.color: copyFileMa.containsMouse ? Theme.borderAccent : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "⧉"
                                color: Theme.accent
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: copyFileMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.copyFileUri(card.modelData)
                            }
                        }

                        // Copy path / URL / text
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 5
                            color: copyTxtMa.containsMouse ? Theme.surface2 : Theme.surface1

                            Text {
                                anchors.centerIn: parent
                                text: "C"
                                color: Theme.subtext0
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                            }
                            MouseArea {
                                id: copyTxtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.copyItemText(card.modelData)
                            }
                        }

                        // Open (xdg-open)
                        Rectangle {
                            visible: card.canOpen
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 5
                            color: openMa.containsMouse ? Theme.surface2 : Theme.surface1

                            Text {
                                anchors.centerIn: parent
                                text: "↗"
                                color: Theme.subtext0
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: openMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.openShelfItem(card.modelData)
                            }
                        }

                        // Pin / Unpin item
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 5
                            color: card.modelData.pinned
                                ? Theme.sapphire
                                : (pinItemMa.containsMouse ? Theme.surface2 : Theme.surface1)

                            Text {
                                anchors.centerIn: parent
                                text: "P"
                                color: card.modelData.pinned ? Theme.accent : Theme.subtext1
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                            }
                            MouseArea {
                                id: pinItemMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.togglePinShelfItem(card.modelData.id)
                            }
                        }

                        // Hapus item
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 5
                            color: delMa.containsMouse ? Theme.maroon : Theme.surface1

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: delMa.containsMouse ? Theme.text : Theme.subtext1
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }
                            MouseArea {
                                id: delMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: IslandState.removeShelfItem(card.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}

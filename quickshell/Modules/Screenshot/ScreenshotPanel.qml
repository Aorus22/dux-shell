import QtQuick
import qs.DCommon.Design
import qs.Common
import qs.DCommon.Widgets as DCommon

// Panel bawah-tengah ala GNOME Shell: tiga mode di atas, kontrol capture /
// record / shutter / kursor di bawah, tombol tutup melayang di pojok kanan
// atas.
Item {
    id: root

    property string mode: "selection"
    property string captureMode: "screenshot"
    property bool includeCursor: false
    property bool recording: false

    signal modeSelected(string mode)
    signal captureModeSelected(string captureMode)
    signal captureRequested()
    signal recordRequested()
    signal cursorToggled()
    signal closeRequested()

    implicitWidth: 356
    implicitHeight: 166

    readonly property var modes: [
        { modeId: "selection", label: "Selection", icon: "crop_free" },
        { modeId: "screen", label: "Screen", icon: "desktop_windows" },
        { modeId: "window", label: "Window", icon: "web_asset" }
    ]

    Rectangle {
        id: background

        anchors.fill: parent
        radius: PopoutMetrics.surfaceRadius
        color: PopoutMetrics.solidSurfaceColor
        border.width: PopoutMetrics.solidBorderWidth
        border.color: PopoutMetrics.solidBorderColor

        // Menelan klik di area kosong panel supaya tidak diteruskan ke canvas
        // seleksi di belakangnya.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
        }
    }

    Row {
        id: modeRow

        anchors.top: parent.top
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8

        Repeater {
            model: root.modes

            delegate: Rectangle {
                id: chip

                required property var modelData
                readonly property bool current: root.mode === modelData.modeId

                width: 100
                height: 70
                radius: DesignSystem.controlRadiusFor(height, true)
                color: chip.current ? DesignSystem.selectedFill
                    : chipMouse.containsMouse
                        ? Theme.withAlpha(Theme.surfaceText, 0.08)
                    : "transparent"
                Behavior on color {
                    ColorAnimation { duration: 120 }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 5

                    DCommon.DIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: chip.modelData.icon
                        size: 22
                        color: chip.current ? Theme.primary
                            : Theme.withAlpha(Theme.surfaceText, 0.82)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: chip.modelData.label
                        color: chip.current ? Theme.onSurface
                            : Theme.withAlpha(Theme.surfaceText, 0.7)
                        font.pixelSize: 11
                        font.weight: chip.current ? Font.Medium : Font.Normal
                    }
                }

                MouseArea {
                    id: chipMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.modeSelected(chip.modelData.modeId)
                }
            }
        }
    }

    // Kontrol bawah: shutter di tengah panel (seperti GNOME), tombol
    // capture/record di kiri, toggle kursor di kanan.
    ScreenshotPanelButton {
        id: captureButton

        icon: "photo_camera"
        pill: true
        // Pill putih menandai mode yang sedang dipilih (screenshot/record),
        // bukan tombol mulainya.
        highlighted: root.captureMode === "screenshot" && !root.recording
        iconColor: Theme.surfaceText
        anchors.left: parent.left
        anchors.leftMargin: 22
        anchors.verticalCenter: shutterButton.verticalCenter
        onClicked: root.captureModeSelected("screenshot")
    }

    ScreenshotPanelButton {
        id: recordButton

        icon: root.recording ? "stop" : "videocam"
        pill: true
        highlighted: root.captureMode === "record" || root.recording
        iconColor: Theme.surfaceText
        anchors.left: captureButton.right
        anchors.leftMargin: 8
        anchors.verticalCenter: shutterButton.verticalCenter
        onClicked: root.captureModeSelected("record")
    }

    Item {
        id: shutterButton

        width: 56
        height: 56
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12

        // Shutter GNOME: cincin putih + celah gelap + lingkaran putih dalam.
        Item {
            anchors.centerIn: parent
            width: 52
            height: 52
            scale: shutterMouse.pressed ? 0.92 : shutterMouse.containsMouse ? 1.05 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: 110
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 2.5
                border.color: Theme.primary
            }

            Rectangle {
                anchors.centerIn: parent
                width: 37
                height: 37
                radius: width / 2
                // Mode record: isi merah supaya jelas shutter akan merekam.
                color: root.captureMode === "record" ? Theme.error : Theme.primary
                Behavior on color {
                    ColorAnimation { duration: 140 }
                }
            }
        }

        MouseArea {
            id: shutterMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.captureRequested()
        }
    }

    ScreenshotPanelButton {
        id: cursorButton

        icon: "arrow_selector_tool"
        pill: true
        // Toggle kursor punya state aktif sendiri; diletakkan di sisi kanan
        // panel, tidak menempel ke tombol shutter.
        active: root.includeCursor
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.verticalCenter: shutterButton.verticalCenter
        onClicked: root.cursorToggled()
    }

    // Tombol tutup melayang di pojok kanan atas panel.
    Rectangle {
        id: closeButton

        width: 34
        height: 34
        radius: DesignSystem.controlRadiusFor(height, true)
        x: root.width - 22
        y: -12
        color: closeMouse.containsMouse
            ? Theme.withAlpha(Theme.primary, 0.18)
            : DesignSystem.cardBg
        border.width: PopoutMetrics.solidBorderWidth
        border.color: PopoutMetrics.solidBorderColor
        Behavior on color {
            ColorAnimation { duration: 110 }
        }

        DCommon.DIcon {
            anchors.centerIn: parent
            name: "close"
            size: 16
            color: Theme.onSurface
        }

        MouseArea {
            id: closeMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeRequested()
        }
    }
}

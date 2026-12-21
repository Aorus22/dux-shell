pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Modules.DBar
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets

// Indikator rekaman layar di bar: titik merah + durasi, klik = stop.
// Saat tidak merekam widget ini menciut ke lebar 0 (seperti PrivacyIndicator)
// supaya tidak meninggalkan celah di bar.
BasePill {
    id: root

    section: "right"

    property var widgetData: null
    property double elapsedMs: 0

    readonly property bool active: ScreenshotService.recording

    function formatElapsed(ms) {
        const total = Math.max(0, Math.floor(ms / 1000));
        const minutes = Math.floor(total / 60);
        const seconds = total % 60;
        return minutes + ":" + (seconds < 10 ? "0" : "") + seconds;
    }

    onClicked: ScreenshotService.stopRecording()

    opacity: root.active ? 1 : 0

    states: [
        State {
            name: "hidden_horizontal"
            when: !root.active && !root.isVerticalOrientation
            PropertyChanges {
                target: root
                width: 0
            }
        },
        State {
            name: "hidden_vertical"
            when: !root.active && root.isVerticalOrientation
            PropertyChanges {
                target: root
                height: 0
            }
        }
    ]

    transitions: [
        Transition {
            NumberAnimation {
                properties: "width,height"
                duration: Theme.shortDuration
                easing.type: Theme.standardEasing
            }
        }
    ]

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.shortDuration
            easing.type: Theme.standardEasing
        }
    }

    Timer {
        interval: 500
        repeat: true
        running: root.active
        onRunningChanged: {
            if (running)
                root.elapsedMs = Date.now() - ScreenshotService.recordingStartedAt;
        }
        onTriggered: root.elapsedMs = Date.now() - ScreenshotService.recordingStartedAt
    }

    content: Component {
        Item {
            implicitWidth: root.active ? row.implicitWidth : 0
            implicitHeight: root.active ? row.implicitHeight : 0

            Row {
                id: row

                anchors.centerIn: parent
                spacing: Theme.spacingXS
                height: 16

                Item {
                    width: 8
                    height: row.height

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.error
                    }
                }

                Item {
                    width: elapsedText.implicitWidth
                    height: row.height

                    StyledText {
                        id: elapsedText

                        anchors.centerIn: parent
                        text: "REC " + root.formatElapsed(root.elapsedMs)
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                    }
                }

                Item {
                    width: Theme.iconSizeSmall
                    height: row.height

                    DIcon {
                        anchors.centerIn: parent
                        name: "stop"
                        size: Theme.iconSizeSmall
                        color: Theme.surfaceText
                    }
                }
            }

        }
    }
}

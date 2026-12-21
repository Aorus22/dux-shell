pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Modules.DBar
import qs.Modules.Plugins
import qs.DCommon.Widgets

// Indikator wireless screen cast di bar: titik biru + durasi, klik = stop.
// Saat tidak sedang cast widget ini menciut ke lebar 0 (seperti ScreenRecordIndicator)
// supaya tidak meninggalkan celah di bar.
BasePill {
    id: root

    section: "right"

    property var widgetData: null
    property var activeUnits: []
    property bool active: false
    property double castStartedAt: 0
    property double elapsedMs: 0
    property bool stopping: false

    readonly property string ctlBin: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-dms-cast-ctl"

    function formatElapsed(ms) {
        const total = Math.max(0, Math.floor(ms / 1000));
        const minutes = Math.floor(total / 60);
        const seconds = total % 60;
        return minutes + ":" + (seconds < 10 ? "0" : "") + seconds;
    }

    function pollCast() {
        if (pollProc.running)
            return;
        pollProc.running = true;
    }

    function stopActiveCasts() {
        if (root.stopping || root.activeUnits.length === 0)
            return;
        root.stopping = true;
        const cmd = [root.ctlBin, "stop", root.activeUnits[0]];
        stopProc.command = cmd;
        stopProc.running = true;
    }

    onClicked: stopActiveCasts()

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

    Process {
        id: pollProc
        command: [root.ctlBin, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const streams = data.active_streams || [];
                    const units = [];
                    for (let i = 0; i < streams.length; i++) {
                        if (streams[i] && streams[i].unit)
                            units.push(streams[i].unit);
                    }
                    root.activeUnits = units;
                    const nowActive = units.length > 0;
                    if (nowActive && !root.active) {
                        root.castStartedAt = Date.now();
                        root.elapsedMs = 0;
                    } else if (!nowActive) {
                        root.castStartedAt = 0;
                        root.elapsedMs = 0;
                    }
                    root.active = nowActive;
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: stopProc
        onExited: (code, status) => {
            root.stopping = false;
            root.pollCast();
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.pollCast()
    }

    Timer {
        interval: 500
        repeat: true
        running: root.active
        onRunningChanged: {
            if (running && root.castStartedAt > 0)
                root.elapsedMs = Date.now() - root.castStartedAt;
        }
        onTriggered: {
            if (root.castStartedAt > 0)
                root.elapsedMs = Date.now() - root.castStartedAt;
        }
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
                        color: Theme.primary
                    }
                }

                Item {
                    width: elapsedText.implicitWidth
                    height: row.height

                    StyledText {
                        id: elapsedText

                        anchors.centerIn: parent
                        text: "CAST " + root.formatElapsed(root.elapsedMs)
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

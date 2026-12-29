import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// Keeps a compositor setting in sync through a helper command: waits for the value to
// settle, skips repeats, and never runs two at once.
Scope {
    id: root

    required property string name
    // Empty while the compositor does not support it
    property var command: []
    property int startupDelay: 700
    property int settleDelay: 160

    readonly property var log: Log.scoped("SettingCommand")
    readonly property bool available: command.length > 0
    property string _applied: ""
    property var _pending: null

    onAvailableChanged: {
        if (!available)
            return;
        delay.interval = startupDelay;
        delay.restart();
    }

    onCommandChanged: {
        if (!available || (delay.running && delay.interval === startupDelay))
            return;
        delay.interval = settleDelay;
        delay.restart();
    }

    function _apply() {
        const signature = command.join(" ");
        if (!available || signature === _applied)
            return;
        _applied = signature;
        if (process.running) {
            _pending = command;
            return;
        }
        process.command = command;
        process.running = true;
    }

    Timer {
        id: delay
        onTriggered: root._apply()
    }

    Process {
        id: process
        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.trim();
                if (message !== "")
                    root.log.warn(root.name + ":", message);
            }
        }
        onExited: exitCode => {
            if (exitCode !== 0)
                root.log.warn(root.name, "failed with code:", exitCode);
            if (!root._pending)
                return;
            const next = root._pending;
            root._pending = null;
            // The process still counts as running inside its own exit handler
            Qt.callLater(() => {
                process.command = next;
                process.running = true;
            });
        }
    }
}

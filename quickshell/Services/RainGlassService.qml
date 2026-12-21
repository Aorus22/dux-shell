pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// [local patch] Rain Glass (labwc + DMS).
// Watches SettingsData.rainGlass* / rainOutdoor* keys and dispatches live
// updates to ~/.local/bin/aorus-labwc-rain-set.py (rc.xml <rain> + SetRain IPC).
Singleton {
    id: root

    readonly property var log: Log.scoped("RainGlassService")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string helper: home + "/.local/bin/aorus-labwc-rain-set.py"

    readonly property bool available: CompositorService.isLabwc
    // Referenced by DMSShell.qml so the singleton stays alive.
    readonly property bool active: available

    readonly property bool enabled: SettingsData.rainGlassEnabled ?? false
    readonly property bool animate: SettingsData.rainGlassAnimation ?? true
    readonly property real intensity: clamp(SettingsData.rainGlassIntensity ?? 0.85, 0, 1)
    readonly property real dropSize: clamp(SettingsData.rainGlassDropSize ?? 13.0, 4, 36)
    readonly property real dropSpeed: clamp(SettingsData.rainGlassDropSpeed ?? 1.0, 0, 5)
    readonly property real blurStrength: clamp(SettingsData.rainGlassBlur ?? 0.58, 0, 1)
    readonly property bool outdoorRain: SettingsData.rainOutdoorEnabled ?? false
    readonly property real windAngle: clamp(SettingsData.rainWindAngle ?? 12.0, -35, 35)

    readonly property var values: ({
            enabled: root.enabled,
            animate: root.animate,
            intensity: root.intensity,
            dropSize: root.dropSize,
            dropSpeed: root.dropSpeed,
            blurStrength: root.blurStrength,
            outdoorRain: root.outdoorRain,
            windAngle: root.windAngle
        })

    onValuesChanged: queueApply()

    // Coordinate with Paper Mode so Rain Glass and Paper Mode don't fight.
    onEnabledChanged: {
        if (enabled && SettingsData.paperModeEnabled) {
            SettingsData.set("paperModeEnabled", false);
        }
    }

    property string lastSignature: ""
    property var pendingCommand: null

    function clamp(value, minimum, maximum) {
        return Math.max(minimum, Math.min(maximum, value));
    }

    function formatValue(value) {
        return String(Math.round(value * 1000) / 1000);
    }

    function buildCommand() {
        const v = root.values;
        return [
            root.helper,
            "enabled=" + (v.enabled ? "yes" : "no"),
            "animate=" + (v.animate ? "yes" : "no"),
            "intensity=" + formatValue(v.intensity),
            "dropSize=" + formatValue(v.dropSize),
            "dropSpeed=" + formatValue(v.dropSpeed),
            "blurStrength=" + formatValue(v.blurStrength),
            "outdoorRain=" + (v.outdoorRain ? "yes" : "no"),
            "windAngle=" + formatValue(v.windAngle)
        ];
    }

    function applyNow() {
        debounceTimer.stop();
        if (!CompositorService.isLabwc) {
            pendingCommand = null;
            return;
        }
        const command = buildCommand();
        const signature = command.join(" ");
        if (signature === lastSignature)
            return;
        lastSignature = signature;
        if (rainProcess.running) {
            pendingCommand = command;
            return;
        }
        rainProcess.command = command;
        rainProcess.running = true;
    }

    function queueApply() {
        if (!CompositorService.isLabwc)
            return;
        debounceTimer.restart();
    }

    Timer {
        id: debounceTimer
        interval: 140
        repeat: false
        onTriggered: root.applyNow()
    }

    Timer {
        id: startupTimer
        interval: 700
        repeat: false
        onTriggered: root.applyNow()
    }

    Process {
        id: rainProcess
        running: false

        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.trim();
                if (message !== "")
                    root.log.warn("aorus-labwc-rain-set.py:", message);
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                root.log.warn("aorus-labwc-rain-set.py failed with code:", exitCode);
            if (root.pendingCommand !== null) {
                const next = root.pendingCommand;
                root.pendingCommand = null;
                Qt.callLater(() => {
                    rainProcess.command = next;
                    rainProcess.running = true;
                });
            }
        }
    }

    onAvailableChanged: {
        if (available)
            startupTimer.restart();
    }

    Component.onCompleted: {
        if (CompositorService.isLabwc)
            startupTimer.start();
    }
}

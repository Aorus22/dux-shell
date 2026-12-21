pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// [patch lokal] Snow & Frost Glass (labwc + DMS).
// Watches SettingsData.snow* keys and dispatches live updates to
// ~/.local/bin/aorus/aorus-labwc-snow-set (rc.xml + SetSnow IPC), while also exposing
// reactive properties for Modules/Snow/SnowOverlay.qml.
Singleton {
    id: root

    readonly property var log: Log.scoped("SnowGlassService")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string helper: home + "/.local/bin/aorus/aorus-labwc-snow-set"

    readonly property bool available: CompositorService.isLabwc
    // Referenced by DMSShell.qml so the singleton stays alive.
    readonly property bool active: available

    readonly property bool enabled: SettingsData.snowGlassEnabled ?? false
    readonly property bool outdoorSnow: SettingsData.snowOutdoorEnabled ?? false
    readonly property bool overlayEnabled: SettingsData.snowOverlayEnabled ?? false
    readonly property bool showHidePill: SettingsData.snowShowHidePill ?? true
    readonly property bool animate: SettingsData.snowAnimation ?? true
    readonly property real intensity: clamp(SettingsData.snowIntensity ?? 0.75, 0, 1)
    readonly property real flakeSize: clamp(SettingsData.snowFlakeSize ?? 6.0, 2, 16)
    readonly property real fallSpeed: clamp(SettingsData.snowFallSpeed ?? 1.0, 0, 3)
    readonly property real frostStrength: clamp(SettingsData.snowFrostStrength ?? 0.65, 0, 1)
    readonly property bool snowCap: SettingsData.snowCapEnabled ?? true
    readonly property real snowCapHeight: clamp(SettingsData.snowCapHeight ?? 8.0, 2, 20)
    readonly property real windAngle: clamp(SettingsData.snowWindAngle ?? 8.0, -35, 35)

    readonly property var values: ({
            enabled: root.enabled,
            animate: root.animate,
            intensity: root.intensity,
            flakeSize: root.flakeSize,
            fallSpeed: root.fallSpeed,
            frostStrength: root.frostStrength,
            snowCap: root.snowCap,
            snowCapHeight: root.snowCapHeight,
            outdoorSnow: root.outdoorSnow,
            windAngle: root.windAngle
        })

    onValuesChanged: queueApply()

    // Coordinate with Rain Glass and Paper Mode so weather/aesthetic modes don't clash.
    onEnabledChanged: {
        if (enabled) {
            if (SettingsData.rainGlassEnabled)
                SettingsData.set("rainGlassEnabled", false);
            if (SettingsData.paperModeEnabled)
                SettingsData.set("paperModeEnabled", false);
        }
    }

    onOutdoorSnowChanged: {
        if (outdoorSnow && SettingsData.rainOutdoorEnabled) {
            SettingsData.set("rainOutdoorEnabled", false);
        }
    }

    function disableAll() {
        SettingsData.set("snowOverlayEnabled", false);
        SettingsData.set("snowOutdoorEnabled", false);
        SettingsData.set("snowGlassEnabled", false);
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
            "flakeSize=" + formatValue(v.flakeSize),
            "fallSpeed=" + formatValue(v.fallSpeed),
            "frostStrength=" + formatValue(v.frostStrength),
            "snowCap=" + (v.snowCap ? "yes" : "no"),
            "snowCapHeight=" + formatValue(v.snowCapHeight),
            "outdoorSnow=" + (v.outdoorSnow ? "yes" : "no"),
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
        if (snowProcess.running) {
            pendingCommand = command;
            return;
        }
        snowProcess.command = command;
        snowProcess.running = true;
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
        interval: 750
        repeat: false
        onTriggered: root.applyNow()
    }

    Process {
        id: snowProcess
        running: false

        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.trim();
                if (message !== "")
                    root.log.warn("labwc-snow-set:", message);
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                root.log.warn("labwc-snow-set failed with code:", exitCode);
            if (root.pendingCommand !== null) {
                const next = root.pendingCommand;
                root.pendingCommand = null;
                Qt.callLater(() => {
                    snowProcess.command = next;
                    snowProcess.running = true;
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

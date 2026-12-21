pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// [local patch] Paper Mode (labwc + DMS): switchable torn-paper aesthetic.
// Mirrors LiquidGlassService.qml: watches SettingsData.paper* keys and dispatches
// live updates to ~/.local/bin/aorus/aorus-labwc-paper-set (rc.xml + labwc IPC + Ghostty/GTK/Zen).
Singleton {
    id: root

    readonly property var log: Log.scoped("PaperModeService")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string helper: home + "/.local/bin/aorus/aorus-labwc-paper-set"

    readonly property bool available: CompositorService.isLabwc
    // Referenced by DMSShell.qml so the singleton stays alive.
    readonly property bool active: available

    readonly property bool enabled: SettingsData.paperModeEnabled ?? false
    readonly property real roughness: clamp(SettingsData.paperTearRoughness ?? 5.0, 0, 12)
    readonly property real grain: clamp(SettingsData.paperGrain ?? 0.04, 0, 0.15)
    readonly property bool showTape: SettingsData.paperShowTape ?? true
    readonly property bool compositorShader: SettingsData.paperCompositorShader ?? true
    readonly property string excludedApps: String(SettingsData.paperExcludedApps ?? "mpv,vlc,imv,steam,gamescope").trim()

    readonly property var values: ({
            enabled: root.enabled,
            roughness: root.roughness,
            grain: root.grain,
            showTape: root.showTape,
            compositorShader: root.compositorShader,
            excludedApps: root.excludedApps
        })

    onValuesChanged: queueApply()

    // Automatically coordinate with Liquid Glass blur so both effects don't fight.
    onEnabledChanged: {
        if (enabled && SettingsData.blurEnabled) {
            SettingsData.set("blurEnabled", false);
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
            "shader=" + (v.enabled && v.compositorShader ? "yes" : "no"),
            "roughness=" + formatValue(v.roughness),
            "grain=" + formatValue(v.grain),
            "tape=" + (v.showTape ? "yes" : "no"),
            "exclude=" + v.excludedApps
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
        if (paperProcess.running) {
            pendingCommand = command;
            return;
        }
        paperProcess.command = command;
        paperProcess.running = true;
    }

    function queueApply() {
        if (!CompositorService.isLabwc)
            return;
        debounceTimer.restart();
    }

    Timer {
        id: debounceTimer
        interval: 160
        repeat: false
        onTriggered: root.applyNow()
    }

    Process {
        id: paperProcess
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.log.warn("aorus-labwc-paper-set exited with code", exitCode);
            }
            if (root.pendingCommand) {
                const next = root.pendingCommand;
                root.pendingCommand = null;
                paperProcess.command = next;
                paperProcess.running = true;
            }
        }
    }

    Component.onCompleted: {
        if (CompositorService.isLabwc && root.enabled) {
            queueApply();
        }
    }
}

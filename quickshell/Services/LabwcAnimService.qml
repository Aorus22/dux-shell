pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// [local patch] Window Animations (labwc): Settings & dock-icon position bridge -> labwc-anim-set.
//
// Syncs minimize/un-minimize style & duration to <animations> in
// ~/.config/labwc/rc.xml + live IPC (?anim), and reports debounced dock icon
// X/Y coordinates per (output, appId) (?dock-icons).
Singleton {
    id: root

    readonly property var log: Log.scoped("LabwcAnimService")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string helper: home + "/.local/bin/aorus-labwc-anim-set.py"

    readonly property bool available: CompositorService.isLabwc
    // Referenced by DMSShell.qml so the singleton stays alive.
    readonly property bool active: available

    readonly property string minimizeStyle: normalizeStyle(SettingsData.labwcMinimizeStyle)
    readonly property int minimizeDuration: clampInt(SettingsData.labwcMinimizeDuration ?? 220, 100, 500)

    readonly property var values: ({
            style: root.minimizeStyle,
            duration: root.minimizeDuration
        })
    onValuesChanged: queueApply()

    property string lastSignature: ""
    property var pendingCommand: null

    property var dockIconMap: ({})
    property string lastDockPayload: ""
    property var pendingDockCommand: null

    function clampInt(value, minimum, maximum) {
        const num = Math.round(Number(value));
        if (isNaN(num))
            return minimum;
        return Math.max(minimum, Math.min(maximum, num));
    }

    function normalizeStyle(value) {
        const s = String(value ?? "windows").trim().toLowerCase();
        if (s === "windows" || s === "macos" || s === "classic" || s === "off")
            return s;
        return "windows";
    }

    function sanitizeToken(value) {
        return String(value ?? "").replace(/[|;\r\n]/g, "").trim();
    }

    function buildCommand() {
        const v = root.values;
        return [root.helper, "style=" + v.style, "duration=" + String(v.duration)];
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
        if (animProcess.running) {
            pendingCommand = command;
            return;
        }
        animProcess.command = command;
        animProcess.running = true;
    }

    function queueApply() {
        if (!CompositorService.isLabwc)
            return;
        debounceTimer.restart();
    }

    function reportDockIcon(outputName, appId, x, y) {
        if (!CompositorService.isLabwc)
            return;
        const out = sanitizeToken(outputName);
        const app = sanitizeToken(appId);
        if (!out || !app)
            return;
        const rx = Math.round(Number(x));
        const ry = Math.round(Number(y));
        if (isNaN(rx) || isNaN(ry))
            return;

        const key = out + "|" + app;
        const prev = dockIconMap[key];
        if (prev && prev.x === rx && prev.y === ry)
            return;

        dockIconMap[key] = {
            output: out,
            appId: app,
            x: rx,
            y: ry
        };
        dockDebounceTimer.restart();
    }

    function flushDockIcons() {
        dockDebounceTimer.stop();
        if (!CompositorService.isLabwc) {
            pendingDockCommand = null;
            return;
        }
        const keys = Object.keys(dockIconMap).sort();
        const parts = [];
        for (let i = 0; i < keys.length; i++) {
            const entry = dockIconMap[keys[i]];
            if (!entry)
                continue;
            parts.push(entry.output + "|" + entry.appId + "|" + entry.x + "|" + entry.y);
        }
        const payload = parts.join(";");
        if (payload === lastDockPayload)
            return;
        lastDockPayload = payload;

        const command = [root.helper, "--dock-icons", payload];
        if (dockProcess.running) {
            pendingDockCommand = command;
            return;
        }
        dockProcess.command = command;
        dockProcess.running = true;
    }

    Timer {
        id: debounceTimer
        interval: 150
        repeat: false
        onTriggered: root.applyNow()
    }

    Timer {
        id: startupTimer
        interval: 1200
        repeat: false
        onTriggered: {
            root.applyNow();
            if (Object.keys(root.dockIconMap).length > 0)
                root.flushDockIcons();
        }
    }

    Timer {
        id: dockDebounceTimer
        interval: 120
        repeat: false
        onTriggered: root.flushDockIcons()
    }

    Process {
        id: animProcess
        running: false

        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.trim();
                if (message !== "")
                    root.log.warn("aorus-labwc-anim-set.py:", message);
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                root.log.warn("aorus-labwc-anim-set.py failed with code:", exitCode);
            if (root.pendingCommand !== null) {
                const next = root.pendingCommand;
                root.pendingCommand = null;
                Qt.callLater(() => {
                    animProcess.command = next;
                    animProcess.running = true;
                });
            }
        }
    }

    Process {
        id: dockProcess
        running: false

        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.trim();
                if (message !== "")
                    root.log.warn("aorus-labwc-anim-set.py (dock):", message);
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                root.log.warn("aorus-labwc-anim-set.py (dock) failed with code:", exitCode);
            if (root.pendingDockCommand !== null) {
                const next = root.pendingDockCommand;
                root.pendingDockCommand = null;
                Qt.callLater(() => {
                    dockProcess.command = next;
                    dockProcess.running = true;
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

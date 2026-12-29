pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.Common
import qs.Services
import "IniFile.js" as IniFile
import "WindowState.js" as WindowState

// The only place in the shell that knows labwc's socket, action names and helpers.
CompositorBackend {
    id: root

    readonly property var log: Log.scoped("LabwcBackend")
    readonly property string helperDir: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-labwc-"
    readonly property var windowActions: ({
            move: "Move",
            resize: "Resize",
            pin: "ToggleAlwaysOnTop",
            snapLockLeft: "ToggleLockSnapLeft",
            snapLockRight: "ToggleLockSnapRight",
            minimize: "Iconify",
            maximize: "ToggleMaximize",
            fullscreen: "ToggleFullscreen",
            close: "Close",
            kill: "ForceClose"
        })

    supportsWindowControl: true
    supportsPinWindow: true
    supportsSnapLock: true
    supportsWindowAnimations: true
    supportsSessionRestore: true
    supportsDisplayModes: true
    supportsWaydroidRules: true
    supportedEffects: ["blur", "paper", "rain", "snow"]
    inputEventCommand: [helperDir + "overview-gestured"]

    // Trails windowState: changes only when the current-workspace filter would, so docks
    // and bars do not re-filter on every focus or geometry change
    property var _filterState: null
    property string _filterSignature: ""
    property string _reportedOutput: ""
    property int _refreshGeneration: 0

    function noteFocusedOutput(name) {
        if (name)
            focusedOutput = name;
    }

    function filterToplevels(toplevels, screenName) {
        return _filterState && toplevels?.length !== undefined ? WindowState.filterToplevels(toplevels, _filterState, screenName) : (toplevels || []);
    }

    function _applyState(state) {
        windowState = state;
        // Only a change overrides noteFocusedOutput()
        if (state.focusedOutput && state.focusedOutput !== _reportedOutput) {
            _reportedOutput = state.focusedOutput;
            focusedOutput = state.focusedOutput;
        }
        const signature = WindowState.filterSignature(state);
        if (_filterState && signature === _filterSignature)
            return;
        _filterSignature = signature;
        _filterState = state;
    }

    function queryWindowState(callback) {
        const generation = ++_refreshGeneration;
        ipc.request("?state", (reply, error) => {
            const state = WindowState.parse(reply);
            if (state && generation === _refreshGeneration)
                _applyState(state);
            callback(state, state ? "" : (error || "Invalid workspace state"));
        });
    }

    function queryCursor(callback) {
        ipc.request("?cursor", reply => {
            const [x, y] = reply.split(/\s+/).map(Number);
            callback(reply !== "" && Number.isFinite(x) && Number.isFinite(y) ? {
                x: x,
                y: y
            } : null);
        });
    }

    function queryActiveWindow(callback) {
        ipc.request("?active-window", reply => {
            try {
                const info = JSON.parse(reply);
                callback({
                    pinned: !!info.alwaysOnTop,
                    snapLock: String(info.lockSnap || "none")
                });
            } catch (error) {
                callback(null);
            }
        });
    }

    function runWindowAction(name) {
        ipc.request(windowActions[name]);
    }

    function activateWindow(id, callback) {
        ipc.command("?activate " + id, callback);
    }

    function closeWindow(id, callback) {
        ipc.command("?close " + id, callback);
    }

    function moveWindow(id, workspaceIndex, callback) {
        ipc.command("?move " + id + " " + workspaceIndex, callback);
    }

    function switchWorkspace(workspaceIndex, callback) {
        ipc.request("GoToDesktop to=" + workspaceIndex, (reply, error) => callback(error || (reply.startsWith("error") ? reply : "")));
    }

    function killWindows(request) {
        const args = [helperDir + "force-close"];
        if (request.appId)
            args.push("--app-id", request.appId);
        if (request.all)
            args.push("--all");
        for (const title of request.titles)
            args.push("--title", title);
        if (request.exec)
            args.push("--exec", request.exec);
        for (const pid of request.pids)
            args.push("--pid", String(pid));
        Quickshell.execDetached(args);
    }

    function notifyAppLaunch() {
        ipc.request("?launch-busy");
    }

    function effectCommand(name, args) {
        return name === "rain" || name === "snow" ? [helperDir + "weather-set", name, ...args] : [helperDir + name + "-set", ...args];
    }

    function windowAnimationCommand(style, durationMs) {
        return [helperDir + "anim-set", "style=" + style, "duration=" + durationMs];
    }

    function setDockIcons(icons) {
        const token = value => value.replace(/[|;\r\n]/g, "").trim();
        ipc.request("?dock-icons " + icons.map(icon => [token(icon.output), token(icon.appId), icon.x, icon.y].join("|")).join(";"));
    }

    // labwc reads the file at login
    function applySessionRestore(enabled, waitForShell, delaySeconds) {
        sessionRestoreFile.reload();
        const current = sessionRestoreFile.text();
        const wanted = IniFile.setValues(current, "general", {
            enabled: enabled,
            wait_for_shell: waitForShell,
            launch_delay: Math.round(delaySeconds),
            shell_unit: "dms.service"
        });
        if (wanted !== current)
            sessionRestoreFile.setText(wanted);
    }

    FileView {
        id: sessionRestoreFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/labwc/session-restore.ini"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => root.log.warn("Cannot save session restore settings:", error)
    }

    function displayProfileCommand(profileId) {
        const script = (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-dms-kanshi-sync";
        return profileId ? [script, profileId] : [script];
    }

    Component.onCompleted: {
        ipc.subscribe();
        refreshDelay.restart();
    }

    LabwcIpc {
        id: ipc
        onStateLine: line => {
            const state = WindowState.parse(line);
            if (!state) {
                root.log.warn("Invalid window state from labwc");
                return;
            }
            root._refreshGeneration++;
            root._applyState(state);
        }
    }

    // labwc without subscriptions reports nothing by itself: ask again whenever the
    // workspace or the window list visibly changed
    Timer {
        id: refreshDelay
        interval: 80
        onTriggered: {
            if (!ipc.subscribed)
                root.queryWindowState(() => {});
        }
    }

    readonly property int _activeWorkspace: (WindowManager.windowsets || []).findIndex(workspace => workspace?.active)
    on_ActiveWorkspaceChanged: refreshDelay.restart()

    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged() {
            refreshDelay.restart();
        }
    }

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            refreshDelay.restart();
        }
    }
}

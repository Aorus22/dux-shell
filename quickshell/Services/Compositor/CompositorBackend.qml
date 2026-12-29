import QtQuick
import Quickshell

// What the shell can ask of a compositor beyond the switches in CompositorService.
// Every default is "not supported". A backend overrides what its compositor can do;
// callers check a capability and never the compositor's name.
Scope {
    // Window list with geometry, plus acting on a window by id: overview, switcher, screenshots
    property bool supportsWindowControl: false
    property bool supportsPinWindow: false
    property bool supportsSnapLock: false
    property bool supportsWindowAnimations: false
    property bool supportsSessionRestore: false
    property bool supportsDisplayModes: false
    property bool supportsWaydroidRules: false
    property var supportedEffects: []

    // Long-running reader for global shortcuts and touchpad gestures, one JSON event per line
    property var inputEventCommand: []

    property string focusedOutput: ""
    // {focusedOutput, workspaces: [{index, name, active, windows: [...]}]}, null until known
    property var windowState: null

    function supportsEffect(name) {
        return supportedEffects.includes(name);
    }

    // The user pressed something on this output, before the compositor reports focus there
    function noteFocusedOutput(name) {
    }

    function filterToplevels(toplevels, screenName) {
        return toplevels;
    }

    // callback(state, error)
    function queryWindowState(callback) {
        callback(null, "unsupported");
    }

    // callback({x, y}) in layout coordinates, or null
    function queryCursor(callback) {
        callback(null);
    }

    // callback({pinned, snapLock: "none" | "left" | "right"}) for the focused window, or null
    function queryActiveWindow(callback) {
        callback(null);
    }

    // Acts on the focused window: move, resize, pin, snapLockLeft, snapLockRight,
    // minimize, maximize, fullscreen, close, kill
    function runWindowAction(name) {
    }

    // callback(error), empty on success
    function activateWindow(id, callback) {
        callback("unsupported");
    }

    function closeWindow(id, callback) {
        callback("unsupported");
    }

    function moveWindow(id, workspaceIndex, callback) {
        callback("unsupported");
    }

    function switchWorkspace(workspaceIndex, callback) {
        callback("unsupported");
    }

    // request: {appId, titles, pids, exec, all}
    function killWindows(request) {
        if (request.pids.length > 0)
            Quickshell.execDetached(["kill", "-9", ...request.pids.map(String)]);
    }

    function notifyAppLaunch() {
    }

    // Commands that apply a setting now and keep it across restarts; empty when unsupported
    function effectCommand(name, args) {
        return [];
    }

    function windowAnimationCommand(style, durationMs) {
        return [];
    }

    // icons: [{output, appId, x, y}], where minimized windows fly to
    function setDockIcons(icons) {
    }

    function applySessionRestore(enabled, waitForShell, delaySeconds) {
    }

    function displayProfileCommand(profileId) {
        return [];
    }
}

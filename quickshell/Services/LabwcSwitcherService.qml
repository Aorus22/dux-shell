pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import LabwcCapture 1.0

// [local patch] Alt+Tab Window Switcher (Quickshell / DMS Material 3 + Thumbnail Preview).
//
// Uses ToplevelManager.toplevels directly (0 ms) in MRU order and caches
// per-window preview thumbnails in the background via
// ~/.local/bin/aorus/aorus-labwc-overview-capture so previews appear instantly on Alt+Tab.
Singleton {
    id: root

    readonly property bool available: CompositorService.isLabwc
    // Referenced by DMSShell.qml so the singleton & MRU tracker stay alive.
    readonly property bool active: available
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string cacheBase: Quickshell.env("XDG_CACHE_HOME") || (home + "/.cache")
    readonly property string captureHelper: home + "/.local/bin/aorus/aorus-labwc-overview-capture"

    property bool open: false
    property var items: []
    property int selectedIndex: 0
    // MRU toplevel order (index 0 = most recently active).
    property var mruList: []
    // Map of key -> "file:///...png?t=..." for each window thumbnail.
    property var previewMap: ({})
    property var pendingCaptures: ({})
    property var pendingBgToplevel: null

    function isSwitchable(tl) {
        if (!tl)
            return false;
        const appId = String(tl.appId || "");
        if (appId === "dev.duxlabs.shell" || appId === "com.danklinux.dms" || appId === "org.quickshell")
            return false;
        return true;
    }

    function keyFor(tl) {
        if (!tl)
            return "";
        return String(tl.appId || "") + "\x1f" + String(tl.title || "");
    }

    function safeHash(text) {
        let h = 2166136261;
        for (let i = 0; i < text.length; i++) {
            h ^= text.charCodeAt(i);
            h = Math.imul(h, 16777619);
        }
        return (h >>> 0).toString(16);
    }

    function identifierFor(tl) {
        if (!tl)
            return "";
        const appId = String(tl.appId || "");
        const title = String(tl.title || "");
        if (!appId && !title)
            return "";
        const workspaces = LabwcOverviewService.workspaces || [];
        let foundId = "";
        let count = 0;
        for (let i = 0; i < workspaces.length; i++) {
            const wins = workspaces[i]?.windows || [];
            for (let j = 0; j < wins.length; j++) {
                const w = wins[j];
                if (w && w.appId === appId && w.title === title && w.identifier) {
                    foundId = String(w.identifier);
                    count++;
                }
            }
        }
        return count === 1 ? foundId : "";
    }

    function previewFor(tl) {
        if (!tl)
            return "";
        const appId = String(tl.appId || "");
        const title = String(tl.title || "");
        const identifier = identifierFor(tl);
        if (CaptureHub.hasFrame(identifier, appId, title))
            return "live";
        return "";
    }

    function captureToplevel(tl, force) {
        if (!available || !tl || tl.minimized || !CaptureHub.available)
            return;
        const appId = String(tl.appId || "");
        const title = String(tl.title || "");
        if (!appId || !title)
            return;
        const identifier = identifierFor(tl);
        if (!force && CaptureHub.hasFrame(identifier, appId, title))
            return;
        CaptureHub.captureSnapshot(identifier, appId, title);
    }

    function captureAll(list, force) {
        for (let i = 0; i < list.length; i++)
            captureToplevel(list[i], force);
    }

    function touchToplevel(tl) {
        if (!isSwitchable(tl))
            return;
        const next = [tl];
        for (let i = 0; i < mruList.length; i++) {
            const item = mruList[i];
            if (item && item !== tl)
                next.push(item);
        }
        mruList = next;
        // Pre-capture the active window in the background so its thumbnail
        // is ready immediately on the next Alt+Tab.
        pendingBgToplevel = tl;
        bgCaptureTimer.restart();
    }

    function syncMru() {
        const current = (ToplevelManager.toplevels?.values || []).filter(tl => isSwitchable(tl));
        const alive = [];
        for (let i = 0; i < mruList.length; i++) {
            if (current.indexOf(mruList[i]) >= 0)
                alive.push(mruList[i]);
        }
        for (let i = 0; i < current.length; i++) {
            if (alive.indexOf(current[i]) < 0)
                alive.push(current[i]);
        }
        // Ensure the currently active window sits at index 0.
        for (let i = 0; i < alive.length; i++) {
            if (alive[i]?.activated) {
                const activeTl = alive.splice(i, 1)[0];
                alive.unshift(activeTl);
                break;
            }
        }
        mruList = alive;
        return alive;
    }

    function step(delta) {
        if (!available)
            return;
        if (!open) {
            const list = syncMru();
            if (list.length === 0)
                return;
            if (list.length === 1) {
                activateItem(list[0]);
                return;
            }
            items = list;
            selectedIndex = delta >= 0 ? 1 : list.length - 1;
            open = true;
            // Defer capture 140 ms so the first Alt+Tab frame renders instantly without
            // forking during pop-in (canceled if Alt is released quickly).
            openCaptureTimer.restart();
            return;
        }
        const count = items.length;
        if (count === 0) {
            open = false;
            return;
        }
        selectedIndex = (selectedIndex + delta + count) % count;
    }

    function next() {
        step(1);
    }

    function prev() {
        step(-1);
    }

    function selectIndex(index) {
        if (!open || index < 0 || index >= items.length)
            return;
        selectedIndex = index;
    }

    function activateItem(tl) {
        if (!tl)
            return;
        touchToplevel(tl);
        if (tl.minimized)
            tl.minimized = false;
        CompositorService.activateToplevel(tl);
    }

    function commit() {
        openCaptureTimer.stop();
        if (!open)
            return;
        const tl = (selectedIndex >= 0 && selectedIndex < items.length)
            ? items[selectedIndex] : null;
        open = false;
        if (tl)
            activateItem(tl);
    }

    function commitIndex(index) {
        if (!open || index < 0 || index >= items.length)
            return;
        selectedIndex = index;
        commit();
    }

    function cancel() {
        openCaptureTimer.stop();
        open = false;
    }

    Timer {
        id: openCaptureTimer
        interval: 140
        repeat: false
        onTriggered: {
            if (!root.open || root.items.length === 0)
                return;
            root.captureToplevel(root.items[0], true);
            root.captureAll(root.items, false);
        }
    }

    Timer {
        id: bgCaptureTimer
        interval: 600
        repeat: false
        onTriggered: {
            if (root.pendingBgToplevel && !root.open)
                root.captureToplevel(root.pendingBgToplevel, true);
        }
    }

    Timer {
        id: startupWarmupTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.available)
                root.captureAll(root.syncMru(), false);
        }
    }

    Component.onCompleted: {
        if (available)
            startupWarmupTimer.start();
    }

    // Track focus across toplevels so MRU order stays accurate on Alt+Tab.
    Instantiator {
        model: root.available ? ToplevelManager.toplevels : null
        delegate: QtObject {
            id: tracker
            required property var modelData
            property var conn: Connections {
                target: tracker.modelData
                function onActivatedChanged() {
                    if (tracker.modelData?.activated)
                        root.touchToplevel(tracker.modelData);
                }
            }
            Component.onCompleted: {
                if (modelData?.activated)
                    root.touchToplevel(modelData);
            }
        }
    }
}

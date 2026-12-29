pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.Common
import qs.Services
import WindowCapture 1.0

Singleton {
    id: root

    readonly property var log: Log.scoped("DesktopOverviewService")
    readonly property var backend: CompositorService.backend
    readonly property bool available: backend.supportsWindowControl
    property bool overviewOpen: false
    property bool closing: false
    // 0 = desktop, 1 = overview fully open. Driven 1:1 while the fingers move,
    // then animated by QML to whichever side wins when they lift.
    property real revealProgress: 0
    property bool gestureActive: false
    property string gestureMode: ""
    property real gestureStartProgress: 0
    // Multiplied by the fling detector so fast swipes stay responsive while
    // slow drags track precisely without feeling overly sensitive.
    property real gestureSpan: 9.0
    property real gestureDistance: 0
    property real gestureDx: 0
    property real gestureDy: 0
    property string gestureIntent: ""
    property real gesturePeakDelta: 0
    property int gestureUpdateCount: 0
    property var verticalSwipeHistory: []
    readonly property real swipeAxisThreshold: 1.5
    readonly property real swipeAxisRatio: 1.15
    readonly property real swipeFlingVelocitySpanPerSec: 1.1
    // 0..1 while the fingers pull the open overview towards the app grid.
    property real gridPull: 0
    property bool appGridDragging: false
    property bool gestureChained: false

    // ------------------------------------------------------------------
    // GNOME-style workspace strip during horizontal 3-finger swipe.
    // Must match how far the compositor shifts workspaces: `dx * 18` px.
    // ------------------------------------------------------------------
    readonly property real workspaceSwipeGain: 18.0
    readonly property real workspaceSwipeLayoutWidth: {
        const screens = Quickshell.screens || [];
        let minX = Number.POSITIVE_INFINITY;
        let maxX = Number.NEGATIVE_INFINITY;
        for (const screen of screens) {
            if (!screen)
                continue;
            const x = Number(screen.x) || 0;
            const width = Number(screen.width) || 0;
            if (width <= 0)
                continue;
            minX = Math.min(minX, x);
            maxX = Math.max(maxX, x + width);
        }
        const width = maxX - minX;
        return width > 0 ? width : 1920;
    }
    property bool workspaceSwipeActive: false
    property bool workspaceSwipeVisible: false
    property real workspaceSwipeRawOffset: 0
    property real workspaceSwipeIndexOffset: 0

    property bool appGridOpen: false
    property bool directAppGrid: false
    property string pendingAppGridMode: ""
    property string pendingAppGridQuery: ""
    property int appGridRequestToken: 0
    property bool keyboardFocusEnabled: true
    property bool activationPending: false
    property bool requestPending: false
    property bool snapshotReady: false
    property int openGeneration: 0
    property int activationGeneration: 0
    property string pendingWindowId: ""
    property string activatingWindowId: ""
    property var workspaces: []
    property int selectedWorkspaceIndex: 0
    property string focusedOutputName: ""
    property string lastError: ""
    property bool panelAlive: false
    property bool panelMapped: false
    readonly property bool launcherOpen: {
        const modal = PopoutService.dankLauncherV2Modal;
        return modal ? modal.spotlightOpen === true : false;
    }

    function workspaceNumberFor(ws) {
        if (!ws)
            return 0;
        const match = String(ws.name ?? "").match(/(\d+)/);
        if (match)
            return parseInt(match[1], 10);
        const byId = parseInt(ws.id ?? "", 10);
        return byId > 0 ? byId : 0;
    }

    readonly property int activeWorkspaceNumber: {
        for (const ws of WindowManager.windowsets || []) {
            if (ws && ws.active)
                return workspaceNumberFor(ws);
        }
        return 0;
    }

    function debugState(): string {
        return JSON.stringify({
            available: available,
            open: overviewOpen,
            closing: closing,
            revealProgress: revealProgress,
            gestureActive: gestureActive,
            gestureMode: gestureMode,
            gesturePeakDelta: gesturePeakDelta,
            gestureStartProgress: gestureStartProgress,
            gestureDistance: gestureDistance,
            gestureDx: gestureDx,
            gestureDy: gestureDy,
            gridPull: gridPull,
            appGridDragging: appGridDragging,
            workspaceSwipeActive: workspaceSwipeActive,
            workspaceSwipeVisible: workspaceSwipeVisible,
            workspaceSwipeOffset: workspaceSwipeIndexOffset,
            workspaceSwipeRaw: workspaceSwipeRawOffset,
            activeWorkspaceNumber: activeWorkspaceNumber,
            windowsetCount: (WindowManager.windowsets || []).length,
            windowsetNames: (WindowManager.windowsets || []).map(ws => ws.name + ":" + ws.active).join(","),
            snapshotReady: snapshotReady,
            capturedWindows: CaptureHub.cachedCount,
            workspaceCount: workspaces.length,
            activeIndex: selectedWorkspaceIndex,
            panelAlive: panelAlive,
            panelMapped: panelMapped,
            focusedOutput: focusedOutputName,
            screens: (Quickshell.screens || []).map(s => s.name).join(","),
            launcherOpen: launcherOpen,
            appGridOpen: appGridOpen,
            directAppGrid: directAppGrid,
            lastError: lastError
        });
    }

    function toggle() {
        if (!available)
            return;
        setOpen(!overviewOpen || closing);
    }

    function showWorkspace() {
        if (!available)
            return;
        if (appGridOpen) {
            closeAppGrid();
            return;
        }
        toggle();
    }

    function closeAppGrid() {
        if (!appGridOpen)
            return;
        const wasDirect = directAppGrid;
        appGridOpen = false;
        appGridDragging = false;
        gridPull = 0;
        directAppGrid = false;
        pendingAppGridMode = "";
        pendingAppGridQuery = "";
        keyboardFocusEnabled = !wasDirect && overviewOpen && !closing;
    }

    function setDebugProgress(value) {
        const progress = Math.max(0, Math.min(1, Number(value) || 0));
        if (progress <= 0.001) {
            revealProgress = 0;
            if (overviewOpen && !closing)
                close();
            return;
        }
        gestureActive = false;
        if (!overviewOpen)
            setOpen(true);
        revealProgress = progress;
    }

    Process {
        id: gestureReader
        running: command.length > 0
        command: root.backend.inputEventCommand
        stdout: SplitParser {
            onRead: line => root.handleGestureLine(line)
        }
        onExited: gestureRestart.restart()
    }

    Timer {
        id: gestureRestart
        interval: 800
        repeat: false
        onTriggered: gestureReader.running = gestureReader.command.length > 0
    }

    function workspaceSwipeBegin() {
        if (!available)
            return;
        workspaceSwitcherHide.stop();
        workspaceSwipeActive = true;
        workspaceSwipeVisible = true;
        workspaceSwipeRawOffset = 0;
        workspaceSwipeIndexOffset = 0;
    }

    function workspaceSwipeUpdate(dx) {
        if (!workspaceSwipeActive)
            return;
        workspaceSwipeRawOffset -= dx * workspaceSwipeGain;
        workspaceSwipeIndexOffset = Math.max(-1, Math.min(1,
            workspaceSwipeRawOffset / workspaceSwipeLayoutWidth));
    }

    function workspaceSwipeFinish() {
        if (!workspaceSwipeActive && !workspaceSwipeVisible)
            return;
        workspaceSwipeActive = false;
        workspaceSwipeRawOffset = 0;
        workspaceSwipeIndexOffset = 0;
        workspaceSwitcherHide.restart();
    }

    function setWorkspaceSwipeDebug(value) {
        workspaceSwitcherHide.stop();
        workspaceSwipeActive = true;
        workspaceSwipeVisible = true;
        const indexOffset = Math.max(-1, Math.min(1, Number(value) || 0));
        workspaceSwipeRawOffset = indexOffset * workspaceSwipeLayoutWidth;
        workspaceSwipeIndexOffset = indexOffset;
    }

    function adjustBrightness(delta) {
        if (!BrightnessService.brightnessAvailable)
            return;
        const targets = BrightnessService.getPreferredDevices();
        const actualDevice = targets[0];
        if (actualDevice && !BrightnessService.devices.some(d => d.id === actualDevice))
            return;
        BrightnessService.lastIpcDevice = actualDevice;
        if (actualDevice && actualDevice !== BrightnessService.currentDevice)
            BrightnessService.setCurrentDevice(actualDevice, false);
        const current = BrightnessService.getDeviceBrightness(actualDevice);
        const info = BrightnessService.getCurrentDeviceInfoByName(actualDevice);
        const minVal = BrightnessService.brightnessMinimum(info);
        const maxVal = BrightnessService.brightnessMaximum(info);
        const next = Math.max(minVal, Math.min(maxVal, current + delta));
        BrightnessService.setGroupBrightness(next, targets);
    }

    function handleHotkey(action) {
        const locked = typeof IdleService !== "undefined" && IdleService.isShellLocked;
        switch (action) {
        case "audioUp":
            if (AudioService.sink?.audio)
                AudioService.adjustDefaultSinkVolume("3", 1);
            return;
        case "audioDown":
            if (AudioService.sink?.audio)
                AudioService.adjustDefaultSinkVolume("3", -1);
            return;
        case "audioMute":
            AudioService.toggleMute();
            return;
        case "brightnessUp":
            adjustBrightness(5);
            return;
        case "brightnessDown":
            adjustBrightness(-5);
            return;
        }
        if (locked)
            return;
        switch (action) {
        case "overviewToggle":
            toggle();
            return;
        case "launcherToggle":
            toggleLauncherFast();
            return;
        case "clipboardToggle":
            if (PopoutService.clipboardHistoryModalLoader)
                PopoutService.toggleClipboardHistory();
            return;
        case "settingsToggle":
            PopoutService.focusOrToggleSettings();
            return;
        case "screenshotSelection":
            ScreenshotService.open("selection");
            return;
        case "screenshotScreen":
            ScreenshotService.open("screen");
            return;
        case "screenshotWindow":
            ScreenshotService.open("window");
            return;
        }
    }

    function openDirectAppGrid() {
        if (!available)
            return;
        if (typeof IdleService !== "undefined" && IdleService.isShellLocked)
            return;
        if (launcherOpen)
            PopoutService.closeDankLauncherV2();
        if (overviewOpen && !closing) {
            openAppGrid();
            return;
        }
        closeAnimation.stop();
        closing = false;
        const focused = CompositorService.getFocusedScreen();
        if (focused && focused.name)
            focusedOutputName = focused.name;
        directAppGrid = true;
        keyboardFocusEnabled = true;
        appGridDragging = false;
        gridPull = 1;
        appGridOpen = true;
    }

    function openDirectAppGridWith(mode, query) {
        if (!available)
            return;
        if (typeof IdleService !== "undefined" && IdleService.isShellLocked)
            return;
        pendingAppGridMode = mode ? String(mode) : "";
        pendingAppGridQuery = query ? String(query) : "";
        appGridRequestToken += 1;
        openDirectAppGrid();
    }

    function toggleDirectAppGridWith(mode, query) {
        if (typeof IdleService !== "undefined" && IdleService.isShellLocked)
            return;
        if (!available) {
            if (mode)
                PopoutService.toggleDankLauncherV2WithMode(mode);
            else if (query)
                PopoutService.toggleDankLauncherV2WithQuery(query);
            else
                PopoutService.toggleDankLauncherV2();
            return;
        }
        if (appGridOpen) {
            closeAppGrid();
            return;
        }
        openDirectAppGridWith(mode, query);
    }

    function toggleLauncherFast() {
        if (typeof IdleService !== "undefined" && IdleService.isShellLocked)
            return;
        if (!available) {
            PopoutService.toggleDankLauncherV2();
            return;
        }
        if (launcherOpen)
            PopoutService.closeDankLauncherV2();
        if (overviewOpen && !closing) {
            if (appGridOpen) {
                closeAppGrid();
                close();
            } else {
                openAppGrid();
            }
            return;
        }
        if (appGridOpen) {
            closeAppGrid();
            return;
        }
        openDirectAppGrid();
    }

    function handleGestureLine(line) {
        let event;
        try {
            event = JSON.parse(line);
        } catch (error) {
            return;
        }
        const tMs = Number(event.t);
        if (event.phase === "begin")
            gestureBegin();
        else if (event.phase === "update")
            gestureUpdate(Number(event.dx) || 0, Number(event.dy) || 0, isFinite(tMs) ? tMs : Date.now());
        else if (event.phase === "end")
            gestureEnd(event.cancelled === true, isFinite(tMs) ? tMs : Date.now());
        else if (event.phase === "superTap")
            toggleLauncherFast();
        else if (event.phase === "hotkey")
            handleHotkey(String(event.action || ""));
        else if (event.phase === "altTab") {
            if (event.shift === true)
                WindowSwitcherService.prev();
            else
                WindowSwitcherService.next();
        }
        else if (event.phase === "altRelease")
            WindowSwitcherService.commit();
        else if (event.phase === "scrollEnd")
            AppGridPageService.endDrag();
        else if (event.phase === "scroll" && (appGridOpen || launcherOpen)) {
            if (event.dx !== undefined)
                AppGridPageService.drag(Number(event.dx) || 0);
            else if (event.step !== undefined)
                AppGridPageService.request(Number(event.step) || 0);
        }
    }

    function _recordVerticalMotion(dy, tMs) {
        const now = isFinite(tMs) && tMs > 0 ? tMs : Date.now();
        const cutoff = now - 120;
        const next = [];
        for (let i = 0; i < verticalSwipeHistory.length; i++) {
            if (verticalSwipeHistory[i].t >= cutoff)
                next.push(verticalSwipeHistory[i]);
        }
        next.push({ t: now, d: -dy });
        if (next.length > 32)
            next.shift();
        verticalSwipeHistory = next;
    }

    // Vertical velocity in `span / sec` (positive = swipe up).
    function _verticalVelocitySpanPerSec(tMs) {
        const now = isFinite(tMs) && tMs > 0 ? tMs : Date.now();
        const cutoff = now - 120;
        const recent = verticalSwipeHistory.filter(e => e.t >= cutoff);
        if (recent.length < 2)
            return 0;
        const first = recent[0];
        const last = recent[recent.length - 1];
        const dt = last.t - first.t;
        if (dt <= 0)
            return 0;
        // Drop fling momentum if fingers rested > 60 ms before lifting.
        if (now - last.t > 60)
            return 0;
        let total = 0;
        for (let i = 1; i < recent.length; i++)
            total += recent[i].d;
        return (total / dt) * 1000.0 / gestureSpan;
    }

    function gestureBegin() {
        if (!available)
            return;
        gestureChained = false;
        gesturePeakDelta = 0;
        gestureDistance = 0;
        gestureDx = 0;
        gestureDy = 0;
        gestureUpdateCount = 0;
        gestureStartProgress = 0;
        gridPull = 0;
        gestureIntent = "";
        verticalSwipeHistory = [];
        workspaceSwitcherHide.stop();
        workspaceSwipeActive = false;
        workspaceSwipeVisible = false;
        workspaceSwipeRawOffset = 0;
        workspaceSwipeIndexOffset = 0;
        appGridDragging = false;
        if (appGridOpen) {
            gestureMode = "close-grid";
            gestureIntent = "vertical";
            gestureActive = true;
            gestureStartProgress = overviewOpen ? 1 : 0;
            gestureDistance = 0;
            gridPull = 1;
            appGridDragging = true;
            return;
        }
        if (launcherOpen) {
            gestureMode = "close-launcher";
            gestureActive = false;
            return;
        }
        gestureMode = "overview";
        gestureActive = false;
        gestureIntent = "pending";
        gestureStartProgress = (overviewOpen && !closing) ? 1 : 0;
    }

    function gestureUpdate(dx, dy, tMs) {
        if (gestureMode === "close-grid") {
            _recordVerticalMotion(dy, tMs);
            gestureDistance += dy;
            gridPull = Math.max(0, Math.min(1,
                1 - gestureDistance / gestureSpan));
            return;
        }
        if (gestureMode === "close-launcher") {
            if (dy > 1.0 && launcherOpen)
                swipeDown();
            return;
        }
        if (gestureMode !== "overview")
            return;

        gestureDx += dx;
        gestureDy += dy;
        let resolvedThisUpdate = false;

        if (gestureIntent === "pending") {
            const absX = Math.abs(gestureDx);
            const absY = Math.abs(gestureDy);
            if (absY >= swipeAxisThreshold && absY >= absX * swipeAxisRatio) {
                gestureIntent = "vertical";
                gestureActive = true;
                gestureDistance = -gestureDy;
                _recordVerticalMotion(gestureDy, tMs);
                resolvedThisUpdate = true;
                if (gestureStartProgress < 1 && (!overviewOpen || closing)) {
                    setOpen(true);
                    revealProgress = 0;
                }
            } else if (absX >= swipeAxisThreshold && absX >= absY * swipeAxisRatio) {
                gestureIntent = "horizontal";
                workspaceSwipeBegin();
                return;
            } else {
                return;
            }
        }
        if (gestureIntent === "horizontal") {
            workspaceSwipeUpdate(dx);
            return;
        }
        if (gestureIntent !== "vertical" || !gestureActive)
            return;

        if (gestureUpdateCount < 3)
            gestureUpdateCount++;
        if (!resolvedThisUpdate) {
            gestureDistance += -dy;
            _recordVerticalMotion(dy, tMs);
        }
        gesturePeakDelta = Math.max(gesturePeakDelta, gestureDistance);

        if (gestureStartProgress >= 1) {
            if (gestureDistance > 0) {
                appGridDragging = true;
                gridPull = Math.max(0, Math.min(1, gestureDistance / gestureSpan));
                revealProgress = 1;
            } else {
                appGridDragging = false;
                gridPull = 0;
                const rawClose = 1 + gestureDistance / gestureSpan;
                revealProgress = Math.max(0, Math.min(1, rawClose));
            }
            return;
        }

        const raw = gestureStartProgress + gestureDistance / gestureSpan;
        revealProgress = Math.max(0, Math.min(1, raw));
    }

    function gestureEnd(cancelled, tMs) {
        const velocity = _verticalVelocitySpanPerSec(tMs);
        verticalSwipeHistory = [];

        if (gestureMode === "close-grid") {
            const closeGrid = !cancelled && (gridPull < 0.62 || velocity < -swipeFlingVelocitySpanPerSec);
            gestureActive = false;
            gestureMode = "";
            gestureIntent = "";
            if (closeGrid) {
                closeAppGrid();
                appGridDragging = false;
            } else {
                gridPull = 1;
                appGridDragging = false;
            }
            return;
        }
        if (gestureMode === "close-launcher") {
            gestureMode = "";
            return;
        }
        if (gestureIntent === "horizontal") {
            gestureMode = "";
            gestureIntent = "";
            gestureActive = false;
            appGridDragging = false;
            workspaceSwipeFinish();
            return;
        }
        if (gestureIntent === "vertical" && gestureMode === "overview"
                && gestureActive && gestureStartProgress >= 1
                && gestureDistance > 0) {
            const openGrid = !cancelled && (gridPull >= 0.42 || velocity > swipeFlingVelocitySpanPerSec);
            gestureActive = false;
            gestureMode = "";
            gestureIntent = "";
            if (openGrid) {
                gestureChained = true;
                gridPull = 1;
                openAppGrid();
                appGridDragging = false;
            } else {
                gridPull = 0;
                appGridDragging = false;
            }
            return;
        }
        if (!gestureActive || gestureIntent !== "vertical"
                || gestureMode !== "overview") {
            gestureMode = "";
            gestureIntent = "";
            gestureActive = false;
            appGridDragging = false;
            return;
        }
        let stayOpen;
        if (cancelled) {
            stayOpen = gestureStartProgress >= 1;
        } else if (gestureStartProgress >= 1) {
            stayOpen = revealProgress >= 0.62 && velocity > -swipeFlingVelocitySpanPerSec;
        } else {
            stayOpen = revealProgress >= 0.32 || velocity > swipeFlingVelocitySpanPerSec;
        }

        gestureMode = "";
        gestureIntent = "";
        gridPull = 0;
        appGridDragging = false;

        if (!stayOpen) {
            if (overviewOpen)
                closing = true;
            revealProgress = 0;
            gestureActive = false;
            if (overviewOpen)
                close();
            return;
        }
        if (!overviewOpen)
            setOpen(true);
        revealProgress = 1;
        gestureActive = false;
    }

    function swipeUp() {
        if (!available)
            return;
        if (appGridOpen || launcherOpen)
            return;
        if (overviewOpen && !closing) {
            openAppGrid();
            return;
        }
        setOpen(true);
    }

    function swipeDown() {
        if (appGridOpen) {
            closeAppGrid();
            return;
        }
        if (launcherOpen) {
            PopoutService.closeDankLauncherV2();
            return;
        }
        if (overviewOpen && !closing)
            close();
    }

    function openAppGrid() {
        if (!overviewOpen || closing || appGridOpen)
            return;
        directAppGrid = false;
        keyboardFocusEnabled = true;
        gridPull = 1;
        appGridOpen = true;
    }

    Timer {
        id: workspaceSwitcherHide
        interval: 600
        repeat: false
        onTriggered: root.workspaceSwipeVisible = false
    }

    onActiveWorkspaceNumberChanged: {
        if (!overviewOpen || closing)
            return;
        requestPending = false;
        refresh();
    }

    Connections {
        target: ToplevelManager.toplevels
        enabled: root.overviewOpen && !root.closing
        function onValuesChanged() {
            root.refresh();
        }
    }

    onLauncherOpenChanged: {
        if (!launcherOpen || !overviewOpen || closing)
            return;
        const wasGrid = appGridOpen;
        Qt.callLater(() => PopoutService.closeDankLauncherV2());
        if (wasGrid) {
            closeAppGrid();
            close();
            return;
        }
        openAppGrid();
    }

    function setOpen(open) {
        if (open && !available)
            return;
        if (open) {
            closeAnimation.stop();
            closing = false;
            if (directAppGrid) {
                directAppGrid = false;
                appGridOpen = false;
                appGridDragging = false;
                gridPull = 0;
            }
            keyboardFocusEnabled = true;
            activationPending = false;
            pendingWindowId = "";
            activatingWindowId = "";
            activationGeneration++;
            if (!overviewOpen) {
                overviewOpen = true;
                selectedWorkspaceIndex = 0;
            }
            openGeneration++;
            requestPending = false;
            snapshotReady = workspaces.length > 0;
            lastError = "";
            if (!gestureActive) {
                revealProgress = 0;
                openRevealTimer.restart();
            }
            refresh();
            return;
        }
        if (!overviewOpen) {
            if (appGridOpen)
                closeAppGrid();
            return;
        }
        openRevealTimer.stop();
        closing = true;
        keyboardFocusEnabled = false;
        appGridOpen = false;
        directAppGrid = false;
        appGridDragging = false;
        gridPull = 0;
        activationPending = false;
        activationGeneration++;
        activationDelay.stop();
        openGeneration++;
        requestPending = false;
        if (!gestureActive)
            revealProgress = 0;
        closeAnimation.restart();
    }

    function close() {
        setOpen(false);
    }

    function refresh() {
        if (!overviewOpen || closing || requestPending)
            return;
        requestPending = true;
        const generation = openGeneration;
        backend.queryWindowState((state, error) => {
            if (generation !== openGeneration || !overviewOpen || closing)
                return;
            requestPending = false;
            if (!state) {
                lastError = error;
                return;
            }
            workspaces = state.workspaces;
            captureWindows(state.workspaces);
            focusedOutputName = state.focusedOutput;
            snapshotReady = true;
            selectedWorkspaceIndex = Math.max(0, Math.min(selectedWorkspaceIndex, workspaces.length - 1));
            lastError = "";
        });
    }

    function captureWindows(snapshotWorkspaces) {
        if (!overviewOpen || closing || !CaptureHub.available)
            return;
        const seen = {};
        for (const workspace of snapshotWorkspaces || []) {
            if (!workspace || !Array.isArray(workspace.windows))
                continue;
            // Active workspace streams live via WindowPreviewItem (live: true);
            // other workspaces are snapshotted to RAM only if not yet cached.
            if (workspace.active)
                continue;
            for (const windowData of workspace.windows) {
                if (!windowData || seen[windowData.id])
                    continue;
                seen[windowData.id] = true;
                if (windowData.appId === "dev.duxlabs.shell" || windowData.minimized)
                    continue;
                const identifier = String(windowData.identifier || "");
                const appId = String(windowData.appId || "");
                const title = String(windowData.title || "");
                if (!identifier && (!appId || !title))
                    continue;
                if (!CaptureHub.hasFrame(identifier, appId, title))
                    CaptureHub.captureSnapshot(identifier, appId, title);
            }
        }
    }

    function matchingToplevel(windowData) {
        if (!windowData || !windowData.appId || !windowData.title)
            return null;

        const snapshotMatches = Object.create(null);
        for (const workspace of workspaces) {
            for (const item of workspace.windows) {
                if (item.appId === windowData.appId && item.title === windowData.title)
                    snapshotMatches[item.id] = true;
            }
        }
        if (Object.keys(snapshotMatches).length !== 1)
            return null;

        const candidates = ToplevelManager.toplevels?.values || [];
        const matches = candidates.filter(toplevel =>
            toplevel.appId === windowData.appId && toplevel.title === windowData.title);
        return matches.length === 1 ? matches[0] : null;
    }

    function switchWorkspace(workspace) {
        if (!workspace || !workspace.index || closing)
            return;
        const target = Number(workspace.index);
        const generation = openGeneration;
        backend.switchWorkspace(target, error => {
            if (generation !== openGeneration || !overviewOpen || closing)
                return;
            if (error) {
                lastError = error;
                return;
            }
            const list = workspaces || [];
            for (let i = 0; i < list.length; i++) {
                if (Number(list[i].index) === target) {
                    selectedWorkspaceIndex = i;
                    break;
                }
            }
            refresh();
        });
    }

    function moveWindow(windowData, workspace) {
        if (!windowData || !workspace || closing)
            return;
        const id = String(windowData.id || "");
        const index = Number(workspace.index || 0);
        if (!/^[0-9]+$/.test(id) || index <= 0)
            return;
        if (windowData.omnipresent)
            return;
        backend.moveWindow(id, index, error => {
            if (error) {
                lastError = error;
                return;
            }
            lastError = "";
            requestPending = false;
            refresh();
        });
    }

    function closeWindow(windowData) {
        if (!windowData || !/^[0-9]+$/.test(windowData.id) || closing)
            return;
        const id = windowData.id;
        backend.closeWindow(id, error => {
            if (error) {
                const toplevel = matchingToplevel(windowData);
                if (toplevel && typeof toplevel.close === "function")
                    toplevel.close();
            }
            requestPending = false;
            Qt.callLater(refresh);
        });
    }

    function activateWindow(windowData) {
        if (!windowData || !/^[0-9]+$/.test(windowData.id)
                || closing || activationPending)
            return;
        activationPending = true;
        keyboardFocusEnabled = false;
        pendingWindowId = windowData.id;
        activatingWindowId = windowData.id;
        const generation = ++activationGeneration;
        activationDelay.restart();
        activationDelay.requestGeneration = generation;
    }

    Timer {
        id: activationDelay
        property int requestGeneration: 0
        interval: 120
        repeat: false
        onTriggered: {
            const generation = requestGeneration;
            const windowId = root.pendingWindowId;
            root.backend.activateWindow(windowId, error => {
                if (generation !== root.activationGeneration || !root.overviewOpen || root.closing)
                    return;
                root.activationPending = false;
                root.pendingWindowId = "";
                if (error) {
                    root.activatingWindowId = "";
                    root.lastError = error;
                    root.keyboardFocusEnabled = true;
                    return;
                }
                root.close();
            });
        }
    }

    Timer {
        id: openRevealTimer
        interval: 16
        repeat: false
        onTriggered: {
            if (root.overviewOpen && !root.closing && !root.gestureActive)
                root.revealProgress = 1;
        }
    }

    function finishClose() {
        closeAnimation.stop();
        if (!overviewOpen && !closing)
            return;
        overviewOpen = false;
        closing = false;
        revealProgress = 0;
        gestureActive = false;
        gestureMode = "";
        pendingWindowId = "";
        activatingWindowId = "";
        lastError = "";
        panelMapped = false;
    }

    Timer {
        id: closeAnimation
        interval: 300
        repeat: false
        onTriggered: root.finishClose()
    }

    Timer {
        interval: 1500
        repeat: true
        running: root.overviewOpen && !root.closing
        onTriggered: root.refresh()
    }
}

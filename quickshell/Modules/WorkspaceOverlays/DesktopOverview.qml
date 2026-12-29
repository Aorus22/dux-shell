pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Design
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Widgets as Widgets
import qs.Modals.DLauncherV2
import qs.Modals.DLauncherV2.Components
import WindowCapture 1.0

// GNOME 40+ style Overview & App Grid on a single layer-shell surface.
//
// - Keep the surface mapped (empty mask while idle) so the first 3-finger
//   swipe frame avoids buffer-allocation stall (~200 ms on i915).
// - 144Hz FrameAnimation smooths incremental touchpad deltas without
//   restarting a NumberAnimation on every event.
// - Workspace cards & spatial window morphing use pure scale+x+y transforms
//   (GPU-composited, no per-frame width/height relayout).
// - App List background uses WindowBlur + translucent tint for full
//   compositor blur matching the launcher.
Scope {
    id: root
    readonly property var service: DesktopOverviewService
    readonly property var focusedScreen: {
        const screens = Quickshell.screens || [];
        return screens.find(s => s.name === service.focusedOutputName)
            || screens[0] || null;
    }
    readonly property int activeWorkspaceIndex: {
        const list = service.workspaces || [];
        const number = service.activeWorkspaceNumber;
        if (number > 0) {
            for (let i = 0; i < list.length; i++)
                if (Number(list[i].index) === number)
                    return i;
        }
        for (let i = 0; i < list.length; i++)
            if (list[i].active)
                return i;
        return -1;
    }

    Component.onCompleted: service.panelAlive = true

    Variants {
        model: root.focusedScreen ? [root.focusedScreen] : []

        PanelWindow {
            id: overviewWindow
            required property var modelData
            screen: modelData
            color: "transparent"

            readonly property real screenW: Math.max(1, modelData?.width || width || 1920)
            readonly property real screenH: Math.max(1, modelData?.height || height || 1080)
            readonly property real screenX: Number(modelData?.x) || 0
            readonly property real screenY: Number(modelData?.y) || 0

            // Target properties driven by service; animated smoothly by
            // FrameAnimation during gestures and explicit NumberAnimation on release
            // (avoids a Behavior.enabled race when gestureActive flips).
            property real targetProgress: root.service.revealProgress
            property real progress: 0
            NumberAnimation {
                id: progressAnim
                target: overviewWindow
                property: "progress"
                duration: 310
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
            }
            function animateProgressTo(target) {
                const clamped = Math.max(0, Math.min(1, target));
                if (Math.abs(progress - clamped) <= 0.001) {
                    progressAnim.stop();
                    progress = clamped;
                    return;
                }
                const baseMs = root.service.closing ? 250 : 310;
                progressAnim.stop();
                progressAnim.from = progress;
                progressAnim.to = clamped;
                progressAnim.duration = Math.max(190,
                    Math.round(baseMs * Math.max(0.7, Math.abs(clamped - progress))));
                progressAnim.restart();
            }
            onTargetProgressChanged: {
                if (!root.service.gestureActive)
                    animateProgressTo(targetProgress);
            }
            onProgressChanged: {
                if (root.service.closing && progress <= 0.005) {
                    progressAnim.stop();
                    progress = 0;
                    root.service.finishClose();
                }
            }

            property real targetAppPageProgress: root.service.appGridDragging
                ? Math.max(0, Math.min(1, root.service.gridPull))
                : (root.service.appGridOpen ? 1 : 0)
            property real appPageProgress: 0
            NumberAnimation {
                id: appPageAnim
                target: overviewWindow
                property: "appPageProgress"
                duration: 310
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
            }
            function animateAppPageTo(target) {
                const clamped = Math.max(0, Math.min(1, target));
                if (Math.abs(appPageProgress - clamped) <= 0.001) {
                    appPageAnim.stop();
                    appPageProgress = clamped;
                    return;
                }
                appPageAnim.stop();
                appPageAnim.from = appPageProgress;
                appPageAnim.to = clamped;
                appPageAnim.duration = Math.max(190,
                    Math.round(310 * Math.max(0.7, Math.abs(clamped - appPageProgress))));
                appPageAnim.restart();
            }
            onTargetAppPageProgressChanged: {
                if (!root.service.appGridDragging)
                    animateAppPageTo(targetAppPageProgress);
            }

            FrameAnimation {
                running: root.service.gestureActive || root.service.appGridDragging
                onTriggered: {
                    // Cap frameTime so wake-up from idle or a single slow frame cannot
                    // force alpha=1 and skip the transition on a quick flick.
                    const dt = Math.min(Math.max(0, frameTime), 1 / 45);
                    const alpha = 1 - Math.exp(-24.0 * dt);
                    if (root.service.gestureActive) {
                        overviewWindow.progress += (overviewWindow.targetProgress - overviewWindow.progress) * alpha;
                    }
                    if (root.service.appGridDragging) {
                        overviewWindow.appPageProgress += (overviewWindow.targetAppPageProgress - overviewWindow.appPageProgress) * alpha;
                    }
                }
            }

            Connections {
                target: root.service
                function onGestureActiveChanged() {
                    if (root.service.gestureActive) {
                        progressAnim.stop();
                    } else {
                        overviewWindow.animateProgressTo(overviewWindow.targetProgress);
                    }
                }
                function onAppGridDraggingChanged() {
                    if (root.service.appGridDragging) {
                        appPageAnim.stop();
                    } else {
                        overviewWindow.animateAppPageTo(overviewWindow.targetAppPageProgress);
                    }
                }
                function onClosingChanged() {
                    if (root.service.closing && overviewWindow.progress <= 0.005) {
                        progressAnim.stop();
                        overviewWindow.progress = 0;
                        root.service.finishClose();
                    }
                }
            }

            readonly property bool activeRender: root.service.overviewOpen
                || root.service.appGridOpen
                || progress > 0.005 || appPageProgress > 0.005
            readonly property bool interactive: (root.service.overviewOpen && !root.service.closing)
                || root.service.appGridOpen
            property bool appPageWarmed: false
            Timer {
                id: appPagePrewarmTimer
                interval: 600
                repeat: false
                running: root.service.available && !overviewWindow.appPageWarmed
                onTriggered: overviewWindow.appPageWarmed = true
            }
            onActiveRenderChanged: {
                root.service.panelMapped = activeRender;
                if (activeRender && !appPageWarmed)
                    appPageWarmed = true;
            }

            readonly property color gridGlassBaseColor: Theme.clearGlassSurfaceActive
                ? Theme.clearGlassBaseColor
                : Theme.surfaceContainer
            readonly property real gridGlassTintAlpha: Theme.clearGlassSurfaceActive
                ? Math.max(0.08, Math.min(0.32, Theme.popupTransparency))
                : Math.max(0.28, Math.min(0.45, Theme.popupTransparency * 0.55))
            readonly property real gridGlassOpacity: (Theme.blurLayersActive
                    && !overviewWindow.paperMode)
                ? Math.max(0, Math.min(1, appPageProgress / 0.85))
                : 0
            readonly property bool gridGlassActive: activeRender
                && Theme.blurLayersActive
                && !overviewWindow.paperMode
                && appPageProgress > 0.005
            onGridGlassActiveChanged: {
                if (gridGlassActive) {
                    Qt.callLater(() => {
                        appGridBlur.kick();
                        if (typeof overviewWindow.update === "function")
                            overviewWindow.update();
                    });
                } else if (typeof overviewWindow.update === "function") {
                    Qt.callLater(overviewWindow.update);
                }
            }

            Widgets.WindowBlur {
                id: appGridBlur
                targetWindow: overviewWindow
                blurEnabled: overviewWindow.gridGlassActive
                surfaceColor: "transparent"
                blurX: 0
                blurY: 0
                blurWidth: overviewWindow.gridGlassActive ? overviewWindow.width : 0
                blurHeight: overviewWindow.gridGlassActive ? overviewWindow.height : 0
                blurRadius: 0
            }

            visible: true
            anchors { top: true; left: true; right: true; bottom: true }
            WlrLayershell.namespace: "dms:desktop-overview"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: overviewWindow.interactive
                && root.service.keyboardFocusEnabled ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            mask: Region {
                item: overviewWindow.interactive ? fullInputMask : null
            }
            Item {
                id: fullInputMask
                visible: false
                anchors.fill: parent
            }

            readonly property real unit: Math.min(width / 1280, height / 720)
            readonly property real dpr: modelData?.devicePixelRatio || 1
            readonly property real dockHeight: 68 * unit

            // GNOME 40+ Workspace Carousel geometry (pure GPU scale, fixed sizes).
            readonly property real stripTopY: 56 * unit
            readonly property real cardAreaTop: 118 * unit
            readonly property real cardAreaBottom: dockHeight + 24 * unit
            readonly property real cardTargetScale: Math.max(0.55, Math.min(0.74,
                (height - cardAreaTop - cardAreaBottom) / Math.max(1, height)))
            readonly property real cardTargetRadius: (DesignSystem.popupRadius * unit) / Math.max(0.2, cardTargetScale)
            readonly property real cardScale: 1 - (1 - cardTargetScale) * progress
            readonly property real cardWidth: width * cardScale
            readonly property real cardHeight: height * cardScale
            readonly property real cardY: cardAreaTop * progress
            readonly property real cardGap: 28 * unit
            readonly property real pageStep: cardWidth + cardGap

            property int pagerBaseIndex: -1
            property real pageOffset: 0
            property bool pagerSettling: false
            property real settleTarget: 0

            readonly property var pagerPages: {
                const list = root.service.workspaces || [];
                const index = (pagerBaseIndex >= 0 && pagerBaseIndex < list.length)
                    ? pagerBaseIndex : root.activeWorkspaceIndex;
                if (index < 0 || list.length === 0)
                    return [null, null, null];
                return [
                    index > 0 ? list[index - 1] : null,
                    list[index],
                    index < list.length - 1 ? list[index + 1] : null
                ];
            }
            function pagerClampOffset(value) {
                if (value < 0 && !pagerPages[0])
                    return Math.max(-0.18, value * 0.25);
                if (value > 0 && !pagerPages[2])
                    return Math.min(0.18, value * 0.25);
                return value;
            }
            function pagerLiveTarget() {
                const active = root.activeWorkspaceIndex;
                if (active === pagerBaseIndex + 1)
                    return 1;
                if (active === pagerBaseIndex - 1)
                    return -1;
                return 0;
            }
            function pagerRetarget(target) {
                if (Math.abs(target - settleTarget) < 0.001)
                    return;
                settleTarget = target;
                settleAnimation.stop();
                settleAnimation.from = pageOffset;
                settleAnimation.to = target;
                settleAnimation.restart();
            }
            function pagerBeginSettle() {
                if (pagerSettling)
                    return;
                const from = pageOffset;
                if (Math.abs(from) < 0.02) {
                    pageOffset = 0;
                    pagerBaseIndex = root.activeWorkspaceIndex;
                    return;
                }
                pagerSettling = true;
                let predicted = 0;
                if (Math.abs(from) >= 0.05)
                    predicted = from > 0 ? 1 : -1;
                if ((predicted > 0 && !pagerPages[2])
                        || (predicted < 0 && !pagerPages[0]))
                    predicted = 0;
                settleTarget = predicted;
                settleAnimation.from = from;
                settleAnimation.to = predicted;
                settleAnimation.restart();
                settleProbe.restart();
            }
            function pagerFinishSettle() {
                const actual = pagerLiveTarget();
                if (pagerSettling) {
                    pagerRetarget(actual);
                    return;
                }
                if (actual === 0)
                    return;
                pagerBaseIndex = root.activeWorkspaceIndex;
                pageOffset = 0;
            }
            function pagerFinishAnimation() {
                pagerBaseIndex = root.activeWorkspaceIndex;
                pageOffset = 0;
                settleTarget = 0;
                pagerSettling = false;
            }

            Timer {
                id: settleProbe
                interval: 120
                repeat: false
                onTriggered: overviewWindow.pagerFinishSettle()
            }
            NumberAnimation {
                id: settleAnimation
                target: overviewWindow
                property: "pageOffset"
                duration: 290
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
                onFinished: overviewWindow.pagerFinishAnimation()
            }
            Connections {
                target: root.service
                function onWorkspaceSwipeActiveChanged() {
                    if (root.service.workspaceSwipeActive) {
                        settleProbe.stop();
                        settleAnimation.stop();
                        overviewWindow.pagerSettling = false;
                        overviewWindow.settleTarget = 0;
                        overviewWindow.pagerBaseIndex = root.activeWorkspaceIndex;
                        overviewWindow.pageOffset = 0;
                    } else {
                        overviewWindow.pagerBeginSettle();
                    }
                }
                function onWorkspaceSwipeIndexOffsetChanged() {
                    if (!root.service.workspaceSwipeActive || overviewWindow.pagerSettling)
                        return;
                    overviewWindow.pageOffset =
                        overviewWindow.pagerClampOffset(root.service.workspaceSwipeIndexOffset);
                }
            }
            Connections {
                target: root
                function onActiveWorkspaceIndexChanged() {
                    if (overviewWindow.pagerSettling) {
                        overviewWindow.pagerRetarget(overviewWindow.pagerLiveTarget());
                        return;
                    }
                    if (root.service.workspaceSwipeVisible)
                        return;
                    overviewWindow.pagerBaseIndex = root.activeWorkspaceIndex;
                    overviewWindow.pageOffset = 0;
                }
            }

            readonly property string wallpaperSource: {
                const s = SessionData.getMonitorWallpaperImage(modelData?.name || "") || "";
                if (!s || s.startsWith("#")) return "";
                return s.startsWith("file://") ? s : "file://" + s;
            }
            property real wallpaperLuminance: Theme.isLightMode ? 0.45 : 0.15
            readonly property string _wallpaperLumaScript: "import sys\nfrom PIL import Image\nim=Image.open(sys.argv[1]).convert('RGB').resize((24,24))\npx=list(im.getdata())[6*24:]\ndef lin(c): c/=255.0; return c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4\nprint(round(sum(0.2126*lin(r)+0.7152*lin(g)+0.0722*lin(b) for r,g,b in px)/len(px),4))"
            readonly property string wallpaperFilePath: {
                const s = SessionData.getMonitorWallpaperImage(modelData?.name || "") || "";
                if (!s || s.startsWith("#")) return "";
                return s.startsWith("file://") ? s.slice(7) : s;
            }
            function _refreshWallpaperLuminance() {
                const path = wallpaperFilePath;
                if (path !== "") {
                    wallpaperLumaProc.running = false;
                    wallpaperLumaProc.command = ["python3", "-c", _wallpaperLumaScript, path];
                    wallpaperLumaProc.running = true;
                } else {
                    const s = SessionData.getMonitorWallpaperImage(modelData?.name || "") || "";
                    wallpaperLuminance = (s && s.startsWith("#")) ? Theme.luminance(Qt.color(s)) : (Theme.isLightMode ? 0.45 : 0.15);
                }
            }
            onWallpaperFilePathChanged: _refreshWallpaperLuminance()
            Component.onCompleted: _refreshWallpaperLuminance()
            readonly property real effectiveAppListLuminance: {
                if (overviewWindow.paperMode)
                    return Theme.isLightMode ? 0.85 : 0.05;
                if (Theme.blurLayersActive) {
                    const a = gridGlassTintAlpha;
                    return wallpaperLuminance * (1 - a) + Theme.luminance(gridGlassBaseColor) * a;
                }
                return Theme.luminance(Theme.background) * 0.28 + Theme.luminance(Theme.surfaceContainer) * 0.72;
            }
            readonly property color appListTextColor: effectiveAppListLuminance < 0.52
                ? "#f5f6fa"
                : "#15171c"

            Process {
                id: wallpaperLumaProc
                running: false
                stdout: SplitParser {
                    onRead: data => {
                        const v = parseFloat(data.trim());
                        if (!isNaN(v)) {
                            overviewWindow.wallpaperLuminance = v;
                            console.info("[DesktopOverview] wallpaperLuma=" + v
                                + " effective=" + overviewWindow.effectiveAppListLuminance.toFixed(3)
                                + " textColor=" + overviewWindow.appListTextColor);
                        }
                    }
                }
            }

            property var dragWindow: null
            property string dragPreviewSource: ""
            property string dragAppIcon: ""
            property real dragPreviewAspect: 1.6
            property bool dragActive: false
            property real dragX: 0
            property real dragY: 0
            property real dragStartX: 0
            property real dragStartY: 0
            property int hoverWorkspace: -1

            WheelHandler {
                acceptedDevices: PointerDevice.TouchPad
                onWheel: event => {
                    if (event.phase === Qt.ScrollEnd)
                        AppGridPageService.endDrag();
                }
            }

            function workspaceAt(x, y) {
                const padX = 6 * unit;
                const padY = 18 * unit;
                for (const child of workspaceStrip.children) {
                    if (!child.workspaceData || !child.visible) continue;
                    const p = child.mapToItem(overviewContent, 0, 0);
                    if (x >= p.x - padX && x <= p.x + child.width + padX
                        && y >= p.y - padY && y <= p.y + child.height + padY)
                        return child.workspaceData;
                }
                return null;
            }

            // [local patch] Pre-baked GPU torn-paper mask & card textures (zero CPU Shapes/Canvas on swipe)
            readonly property bool paperMode: DesignSystem.paper || (SettingsData.paperModeEnabled ?? false)
            readonly property var tilePaperMasks: [tilePaperMask0, tilePaperMask1, tilePaperMask2, tilePaperMask3]

            Image {
                id: desktopPaperMask
                visible: false
                width: 1280
                height: 720
                source: Qt.resolvedUrl("assets/paper-desktop-mask.png")
                asynchronous: true
                cache: true
                smooth: true
                layer.enabled: overviewWindow.paperMode
                layer.smooth: true
            }
            Image {
                id: tilePaperMask0
                visible: false
                width: 640
                height: 420
                source: Qt.resolvedUrl("assets/paper-tile-mask-0.png")
                asynchronous: true
                cache: true
                smooth: true
                layer.enabled: overviewWindow.paperMode
                layer.smooth: true
            }
            Image {
                id: tilePaperMask1
                visible: false
                width: 640
                height: 420
                source: Qt.resolvedUrl("assets/paper-tile-mask-1.png")
                asynchronous: true
                cache: true
                smooth: true
                layer.enabled: overviewWindow.paperMode
                layer.smooth: true
            }
            Image {
                id: tilePaperMask2
                visible: false
                width: 640
                height: 420
                source: Qt.resolvedUrl("assets/paper-tile-mask-2.png")
                asynchronous: true
                cache: true
                smooth: true
                layer.enabled: overviewWindow.paperMode
                layer.smooth: true
            }
            Image {
                id: tilePaperMask3
                visible: false
                width: 640
                height: 420
                source: Qt.resolvedUrl("assets/paper-tile-mask-3.png")
                asynchronous: true
                cache: true
                smooth: true
                layer.enabled: overviewWindow.paperMode
                layer.smooth: true
            }
            Repeater {
                model: overviewWindow.paperMode ? 5 : 0
                delegate: Image {
                    required property int index
                    visible: false
                    source: index < 4
                        ? Qt.resolvedUrl("assets/paper-tile-card-" + index + (Theme.isLightMode ? "" : "-dark") + ".png")
                        : Qt.resolvedUrl("assets/paper-washi-tape.png")
                    asynchronous: true
                    cache: true
                }
            }

            Item {
                id: overviewContent
                anchors.fill: parent
                visible: overviewWindow.activeRender
                opacity: (root.service.closing
                        || (root.service.gestureActive && root.service.gestureStartProgress >= 1
                            && root.service.gestureMode === "overview"))
                    ? Math.max(0, Math.min(1, overviewWindow.progress / 0.14))
                    : 1
                layer.enabled: opacity > 0.005 && opacity < 0.998

                Rectangle {
                    id: desktopCardMask
                    visible: false
                    width: overviewWindow.width
                    height: overviewWindow.height
                    radius: overviewWindow.cardTargetRadius
                    color: "#ffffff"
                    layer.enabled: overviewWindow.activeRender && !overviewWindow.paperMode
                }

                // GNOME Overview backdrop (DMS theme in glass mode, warm kraft paper in Paper Mode).
                Rectangle {
                    anchors.fill: parent
                    color: overviewWindow.paperMode ? (Theme.isLightMode ? "#E5DCC5" : "#171B21") : Theme.background
                    opacity: Math.min(1, overviewWindow.progress * 1.4)
                        * (1 - overviewWindow.gridGlassOpacity)
                }
                // App List backdrop: transparent glass so the desktop blur shows clearly.
                // Keep alpha >= 0.08 in Clear Glass to pass Tahoe's body_gate (>= 0.048)
                // so compositor blur stays full even at low popupTransparency.
                Rectangle {
                    anchors.fill: parent
                    visible: Theme.blurLayersActive && !overviewWindow.paperMode
                    color: Theme.withAlpha(overviewWindow.gridGlassBaseColor, overviewWindow.gridGlassTintAlpha)
                    opacity: overviewWindow.gridGlassOpacity
                }
                // Fallback when compositor blur is disabled or Paper Mode is active.
                Rectangle {
                    anchors.fill: parent
                    visible: !Theme.blurLayersActive || overviewWindow.paperMode
                    color: overviewWindow.paperMode
                        ? Theme.withAlpha(Theme.isLightMode ? "#E8DFC8" : "#1E232A", 0.92)
                        : Theme.withAlpha(Theme.surfaceContainer, 0.72)
                    opacity: overviewWindow.appPageProgress
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: overviewWindow.interactive && !root.service.appGridOpen
                    onClicked: root.service.close()
                }

                // ----------------------------------------------------------
                // 1. GNOME 40+ Workspace Carousel Stage
                // ----------------------------------------------------------
                FocusScope {
                    id: canvas
                    anchors.fill: parent
                    visible: overviewWindow.progress > 0.005
                    focus: !root.service.appGridOpen
                    enabled: overviewWindow.appPageProgress < 0.5
                    opacity: Math.max(0, 1 - overviewWindow.appPageProgress * 1.18)
                    y: -84 * overviewWindow.unit * overviewWindow.appPageProgress
                    scale: 1 - 0.14 * overviewWindow.appPageProgress
                    transformOrigin: Item.Top

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            root.service.close(); event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            root.service.openAppGrid(); event.accepted = true;
                        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                            const count = root.service.workspaces.length;
                            if (count) {
                                const nextIdx = (root.service.selectedWorkspaceIndex
                                    + (event.key === Qt.Key_Left ? count - 1 : 1)) % count;
                                root.service.selectedWorkspaceIndex = nextIdx;
                                const ws = root.service.workspaces[nextIdx];
                                if (ws) root.service.switchWorkspace(ws);
                            }
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            const ws = root.service.workspaces[root.service.selectedWorkspaceIndex];
                            if (ws) root.service.switchWorkspace(ws);
                            event.accepted = true;
                        }
                    }

                    Item {
                        id: pagerViewport
                        anchors.fill: parent
                        clip: true

                        Item {
                            id: pager
                            readonly property real centerCardX: (overviewWindow.width - overviewWindow.cardWidth) / 2
                            width: overviewWindow.pageStep * 3
                            height: pagerViewport.height
                            x: centerCardX - overviewWindow.pageStep
                                - overviewWindow.pageOffset * overviewWindow.pageStep

                            Repeater {
                                model: 3
                                delegate: Item {
                                    id: page
                                    required property int index
                                    readonly property var workspaceData:
                                        overviewWindow.pagerPages[index] || null
                                    readonly property bool isCurrent: index === 1
                                    readonly property var pageWindows:
                                        (workspaceData?.windows || []).filter(w =>
                                            w.appId !== "dev.duxlabs.shell"
                                            && w.width > 0 && w.height > 0)
                                    readonly property int pageColumns:
                                        pageWindows.length <= 2
                                            ? Math.max(1, pageWindows.length)
                                            : (pageWindows.length <= 6 ? 3 : 4)
                                    readonly property int pageRows:
                                        Math.max(1, Math.ceil(pageWindows.length / pageColumns))
                                    readonly property real distFromCenter:
                                        Math.abs((index - 1) - overviewWindow.pageOffset)
                                    readonly property real cardRadius: overviewWindow.cardTargetRadius

                                    x: index * overviewWindow.pageStep
                                    y: overviewWindow.cardY
                                    width: overviewWindow.width
                                    height: overviewWindow.height
                                    scale: overviewWindow.cardScale
                                    transformOrigin: Item.TopLeft
                                    visible: workspaceData !== null && (isCurrent || overviewWindow.progress > 0.08)
                                    opacity: isCurrent ? 1 : Math.min(1, Math.max(0, (overviewWindow.progress - 0.12) / 0.55)) * Math.max(0.55, 1 - distFromCenter * 0.28)
                                    z: isCurrent ? 2 : 1

                                    // Workspace desktop card frame (pure GPU scale + MultiEffect rounded/torn clip).
                                    Rectangle {
                                        id: desktopCard
                                        anchors.fill: parent
                                        radius: overviewWindow.paperMode ? 0 : page.cardRadius
                                        color: overviewWindow.paperMode ? "transparent" : Theme.surfaceContainerLowest
                                        clip: !overviewWindow.paperMode

                                        Image {
                                            anchors.fill: parent
                                            source: overviewWindow.wallpaperSource
                                            sourceSize: Qt.size(Math.min(1920, Math.round(overviewWindow.width)),
                                                Math.min(1080, Math.round(overviewWindow.height)))
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                            opacity: 1 - 0.18 * overviewWindow.progress
                                            layer.enabled: overviewWindow.progress > 0.005
                                            layer.effect: MultiEffect {
                                                maskEnabled: true
                                                maskSource: overviewWindow.paperMode ? desktopPaperMask : desktopCardMask
                                                maskThresholdMin: 0.5
                                                maskSpreadAtMin: 1
                                            }
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: !overviewWindow.paperMode
                                            radius: page.cardRadius
                                            color: Theme.withAlpha("#000000", 0.22 * overviewWindow.progress)
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: !overviewWindow.paperMode
                                            radius: page.cardRadius
                                            color: "transparent"
                                            border.width: overviewWindow.progress > 0.05 ? 2 : 0
                                            border.color: page.isCurrent
                                                ? Theme.withAlpha(Theme.onSurface, 0.22 * overviewWindow.progress)
                                                : Theme.withAlpha(Theme.outline, 0.25 * overviewWindow.progress)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: overviewWindow.interactive && !page.isCurrent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (page.workspaceData)
                                                    root.service.switchWorkspace(page.workspaceData);
                                            }
                                        }

                                        Item {
                                            id: windowStage
                                            readonly property real padX: 38 * overviewWindow.unit
                                            readonly property real padY: 36 * overviewWindow.unit
                                            readonly property real stageX: padX
                                            readonly property real stageY: padY
                                            readonly property real stageW: Math.max(1, desktopCard.width - padX * 2)
                                            readonly property real stageH: Math.max(1, desktopCard.height - padY * 2 - 28 * overviewWindow.unit)
                                            readonly property real gapX: 28 * overviewWindow.unit
                                            readonly property real gapY: 32 * overviewWindow.unit
                                            readonly property real maxRowH: page.pageRows === 1
                                                ? stageH * 0.84 : stageH
                                            readonly property real rowHeight: Math.max(110 * overviewWindow.unit,
                                                Math.min(maxRowH,
                                                    (stageH - gapY * (page.pageRows - 1)) / page.pageRows))
                                            readonly property real slotWidth:
                                                (stageW - gapX * (page.pageColumns - 1)) / page.pageColumns
                                            anchors.fill: parent

                                            Repeater {
                                                model: page.pageWindows
                                                delegate: Item {
                                                    id: tile
                                                    required property var modelData
                                                    required property int index
                                                    readonly property var windowData: modelData
                                                    readonly property int rowIdx: Math.floor(index / page.pageColumns)
                                                    readonly property int colIdx: index % page.pageColumns
                                                    readonly property int itemsInThisRow: Math.min(page.pageColumns,
                                                        page.pageWindows.length - rowIdx * page.pageColumns)
                                                    readonly property real rowTotalW: itemsInThisRow * windowStage.slotWidth
                                                        + Math.max(0, itemsInThisRow - 1) * windowStage.gapX
                                                    readonly property real rowStartX: windowStage.stageX
                                                        + (windowStage.stageW - rowTotalW) / 2
                                                    readonly property real totalRowsH: page.pageRows * windowStage.rowHeight
                                                        + Math.max(0, page.pageRows - 1) * windowStage.gapY
                                                    readonly property real rowStartY: windowStage.stageY
                                                        + (windowStage.stageH - totalRowsH) / 2

                                                    readonly property real aspect: Math.max(0.65, Math.min(2.4,
                                                        windowData.width / Math.max(1, windowData.height)))
                                                    readonly property real slotFrameW: Math.max(64, Math.min(windowStage.slotWidth,
                                                        windowStage.rowHeight * aspect))
                                                    readonly property real slotFrameH: Math.max(48, Math.min(windowStage.rowHeight,
                                                        windowStage.slotWidth / aspect))
                                                    readonly property real slotX: rowStartX
                                                        + colIdx * (windowStage.slotWidth + windowStage.gapX)
                                                        + (windowStage.slotWidth - slotFrameW) / 2
                                                    readonly property real slotY: rowStartY
                                                        + rowIdx * (windowStage.rowHeight + windowStage.gapY)
                                                        + (windowStage.rowHeight - slotFrameH) / 2

                                                    // Native desktop coordinates within desktopCard (1920x1080).
                                                    readonly property real srcX: ((windowData.x - overviewWindow.screenX)
                                                        / overviewWindow.screenW) * desktopCard.width
                                                    readonly property real srcY: ((windowData.y - overviewWindow.screenY)
                                                        / overviewWindow.screenH) * desktopCard.height
                                                    readonly property real srcW: Math.max(32, (windowData.width
                                                        / overviewWindow.screenW) * desktopCard.width)
                                                    readonly property real srcH: Math.max(24, (windowData.height
                                                        / overviewWindow.screenH) * desktopCard.height)
                                                    readonly property real srcCenterX: srcX + srcW / 2
                                                    readonly property real srcCenterY: srcY + srcH / 2
                                                    readonly property real dstCenterX: slotX + slotFrameW / 2
                                                    readonly property real dstCenterY: slotY + slotFrameH / 2
                                                    readonly property real srcScale: Math.max(0.25, Math.min(3.5,
                                                        Math.min(srcW / slotFrameW, srcH / slotFrameH)))

                                                    readonly property real morphT: (page.isCurrent
                                                            && (!windowData.minimized || tile.isTargetWindow))
                                                        ? overviewWindow.progress : 1.0

                                                    readonly property bool imageReady: shotLive.hasFrame
                                                    readonly property var entry: DesktopEntries.heuristicLookup(
                                                        Paths.moddedAppId(windowData.appId || ""))
                                                    readonly property string appIcon: Paths.getAppIcon(windowData.appId || "", entry)
                                                    readonly property bool hovered: tileMouse.containsMouse || closeMouse.containsMouse
                                                    readonly property bool isTargetWindow:
                                                        root.service.activatingWindowId !== ""
                                                            ? (windowData.id === root.service.activatingWindowId)
                                                            : windowData.focused
                                                    readonly property real chromeAlpha: Math.max(0, Math.min(1,
                                                        (overviewWindow.progress - 0.35) / 0.5))

                                                    width: slotFrameW
                                                    height: slotFrameH
                                                    x: (srcCenterX + (dstCenterX - srcCenterX) * morphT) - width / 2
                                                    y: (srcCenterY + (dstCenterY - srcCenterY) * morphT) - height / 2
                                                    z: ((hovered && !overviewWindow.dragActive && overviewWindow.progress > 0.85) ? 200 : 0)
                                                        + (tile.isTargetWindow ? 100 : Math.max(0, page.pageWindows.length - tile.index))
                                                    scale: (srcScale + (1.0 - srcScale) * morphT)
                                                        * ((hovered && !overviewWindow.dragActive && overviewWindow.progress > 0.85) ? 1.03 : 1.0)
                                                    transformOrigin: Item.Center
                                                    Behavior on scale {
                                                        enabled: !root.service.gestureActive && overviewWindow.progress > 0.98
                                                        NumberAnimation {
                                                            duration: 150
                                                            easing.type: Easing.BezierSpline
                                                            easing.bezierCurve: [0.16, 1.0, 0.3, 1.0]
                                                        }
                                                    }
                                                    readonly property bool isBeingDragged: overviewWindow.dragActive
                                                        && overviewWindow.dragWindow !== null
                                                        && overviewWindow.dragWindow.id === windowData.id
                                                    opacity: tile.isBeingDragged
                                                        ? 0.18
                                                        : (tile.isTargetWindow ? 1 : (windowData.minimized ? overviewWindow.progress : 1))

                                                    // [local patch] Pre-baked GPU torn-paper backing frame (zero Canvas/shadowBlur on main thread)
                                                    Image {
                                                        anchors.fill: parent
                                                        anchors.margins: -14
                                                        visible: overviewWindow.paperMode
                                                        source: Qt.resolvedUrl("assets/paper-tile-card-" + (tile.index % 4) + (Theme.isLightMode ? "" : "-dark") + ".png")
                                                        fillMode: Image.Stretch
                                                        asynchronous: true
                                                        cache: true
                                                        smooth: true
                                                    }
                                                    Image {
                                                        visible: overviewWindow.paperMode && (SettingsData.paperShowTape ?? true)
                                                        width: Math.min(54, Math.max(30, tile.width * 0.22))
                                                        height: 14
                                                        x: tile.index % 2 === 0 ? (tile.width - width * 0.65) : (-width * 0.35)
                                                        y: -11
                                                        rotation: tile.index % 2 === 0 ? 16 : -16
                                                        source: Qt.resolvedUrl("assets/paper-washi-tape.png")
                                                        fillMode: Image.Stretch
                                                        asynchronous: true
                                                        cache: true
                                                        smooth: true
                                                        z: 2
                                                    }

                                                    Rectangle {
                                                        id: preview
                                                        anchors.fill: parent
                                                        radius: overviewWindow.paperMode ? 0 : (10 * overviewWindow.unit * tile.morphT)
                                                        color: overviewWindow.paperMode ? "transparent" : DesignSystem.cardBg
                                                        border.width: overviewWindow.paperMode ? 0 : (windowData.focused || tile.hovered ? 2 : 1)
                                                        border.color: tile.hovered
                                                            ? Theme.withAlpha("#ffffff", 0.72 * tile.chromeAlpha)
                                                            : (windowData.focused
                                                                ? Theme.withAlpha(Theme.primary, 0.85 * tile.chromeAlpha)
                                                                : Theme.withAlpha("#ffffff", 0.16 * tile.chromeAlpha))
                                                        clip: !overviewWindow.paperMode

                                                        // Show icon fallback immediately while the screenshot decodes.
                                                        Image {
                                                            anchors.centerIn: parent
                                                            width: 64 * overviewWindow.unit; height: width
                                                            opacity: tile.imageReady ? 0 : 1
                                                            source: tile.appIcon
                                                            sourceSize: Qt.size(128, 128)
                                                        }
                                                        Rectangle {
                                                            id: tileMask
                                                            anchors.fill: parent
                                                            radius: 10 * overviewWindow.unit
                                                            color: "#ffffff"
                                                            visible: false
                                                            layer.enabled: tile.imageReady && !overviewWindow.paperMode
                                                            layer.smooth: true
                                                            layer.textureSize: Qt.size(
                                                                Math.max(1, Math.round(tileMask.width * overviewWindow.dpr)),
                                                                Math.max(1, Math.round(tileMask.height * overviewWindow.dpr)))
                                                        }
                                                        WindowPreviewItem {
                                                            id: shotLive
                                                            anchors.fill: parent
                                                            identifier: String(tile.windowData.identifier || "")
                                                            appId: String(tile.windowData.appId || "")
                                                            windowTitle: String(tile.windowData.title || "")
                                                            live: root.service.overviewOpen
                                                                && !root.service.closing
                                                                && !root.service.appGridOpen
                                                                && page.isCurrent
                                                                && !tile.windowData.minimized
                                                            targetFps: 30
                                                            opacity: tile.imageReady ? 1 : 0
                                                            layer.enabled: tile.imageReady && overviewWindow.progress > 0.005
                                                            layer.smooth: true
                                                            layer.mipmap: true
                                                            layer.textureSize: Qt.size(
                                                                Math.max(1, Math.round(preview.width * overviewWindow.dpr)),
                                                                Math.max(1, Math.round(preview.height * overviewWindow.dpr)))
                                                            layer.effect: MultiEffect {
                                                                maskEnabled: true
                                                                maskSource: overviewWindow.paperMode
                                                                    ? overviewWindow.tilePaperMasks[tile.index % 4]
                                                                    : tileMask
                                                                maskThresholdMin: 0.5
                                                                maskSpreadAtMin: 1
                                                            }
                                                            Behavior on opacity {
                                                                NumberAnimation { duration: 120 }
                                                            }
                                                        }
                                                    }

                                                    Rectangle {
                                                        anchors.horizontalCenter: preview.horizontalCenter
                                                        y: preview.height - 24 * overviewWindow.unit
                                                        width: 48 * overviewWindow.unit
                                                        height: width
                                                        radius: DesignSystem.cardRadius * overviewWindow.unit
                                                        color: overviewWindow.paperMode
                                                            ? (Theme.isLightMode ? "#F3ECDC" : "#272D35")
                                                            : Theme.withAlpha("#161b24", 0.92)
                                                        border.width: 1
                                                        border.color: overviewWindow.paperMode
                                                            ? (Theme.isLightMode ? "#C5B9A0" : "#39414B")
                                                            : Theme.withAlpha("#ffffff", 0.22)
                                                        opacity: tile.chromeAlpha
                                                        Image {
                                                            anchors.centerIn: parent
                                                            width: 34 * overviewWindow.unit; height: width
                                                            source: tile.appIcon
                                                            sourceSize: Qt.size(
                                                                Math.max(64, Math.round(width * overviewWindow.dpr * 2)),
                                                                Math.max(64, Math.round(height * overviewWindow.dpr * 2)))
                                                            smooth: true
                                                            mipmap: true
                                                        }
                                                    }

                                                    Rectangle {
                                                        id: closeBtn
                                                        width: 32 * overviewWindow.unit
                                                        height: width
                                                        radius: width / 2
                                                        anchors.top: preview.top
                                                        anchors.right: preview.right
                                                        anchors.topMargin: -10 * overviewWindow.unit
                                                        anchors.rightMargin: -10 * overviewWindow.unit
                                                        z: 10
                                                        color: closeMouse.containsMouse ? "#e5534b"
                                                            : (overviewWindow.paperMode ? (Theme.isLightMode ? "#E5DCC5" : "#272D35") : "#2b303a")
                                                        border.width: 1
                                                        border.color: overviewWindow.paperMode
                                                            ? (Theme.isLightMode ? "#B7A98E" : "#4A525C")
                                                            : Theme.withAlpha("#ffffff", 0.28)
                                                        visible: tile.hovered && !overviewWindow.dragActive
                                                            && overviewWindow.progress > 0.85
                                                        opacity: tile.chromeAlpha
                                                        DIcon {
                                                            anchors.centerIn: parent
                                                            name: "close"
                                                            size: 16 * overviewWindow.unit
                                                            color: closeMouse.containsMouse
                                                                ? "white"
                                                                : (PopoutMetrics.tooltipTextColor)
                                                        }
                                                        MouseArea {
                                                            id: closeMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            preventStealing: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.service.closeWindow(tile.windowData)
                                                        }
                                                    }

                                                    Rectangle {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        y: preview.height + 28 * overviewWindow.unit
                                                        width: Math.min(tile.width + 60 * overviewWindow.unit,
                                                            titleLabel.implicitWidth + 28 * overviewWindow.unit)
                                                        height: 28 * overviewWindow.unit
                                                        radius: PopoutMetrics.tooltipRadius
                                                        color: PopoutMetrics.tooltipColor
                                                        border.width: 1
                                                        border.color: PopoutMetrics.tooltipBorderColor
                                                        visible: tile.hovered && !overviewWindow.dragActive
                                                            && overviewWindow.progress > 0.85
                                                        StyledText {
                                                            id: titleLabel
                                                            anchors.centerIn: parent
                                                            width: parent.width - 20 * overviewWindow.unit
                                                            text: tile.windowData.title || tile.windowData.appId || "Window"
                                                            color: PopoutMetrics.tooltipTextColor
                                                            font.pixelSize: Math.round(14.5 * overviewWindow.unit)
                                                            renderType: Text.CurveRendering
                                                            renderTypeQuality: Text.VeryHighRenderTypeQuality
                                                            elide: Text.ElideRight
                                                            horizontalAlignment: Text.AlignHCenter
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: tileMouse
                                                        anchors.fill: preview
                                                        hoverEnabled: true
                                                        preventStealing: true
                                                        cursorShape: overviewWindow.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                        onPressed: mouse => {
                                                            overviewWindow.dragWindow = tile.windowData;
                                                            overviewWindow.dragPreviewSource = "";
                                                            overviewWindow.dragAppIcon = tile.appIcon;
                                                            overviewWindow.dragPreviewAspect = tile.aspect;
                                                            overviewWindow.dragActive = false;
                                                            overviewWindow.dragStartX = mouse.x;
                                                            overviewWindow.dragStartY = mouse.y;
                                                            const p = mapToItem(overviewContent, mouse.x, mouse.y);
                                                            overviewWindow.dragX = p.x; overviewWindow.dragY = p.y;
                                                        }
                                                        onPositionChanged: mouse => {
                                                            if (!pressed || !overviewWindow.dragWindow) return;
                                                            if (!overviewWindow.dragActive) {
                                                                const dx = mouse.x - overviewWindow.dragStartX;
                                                                const dy = mouse.y - overviewWindow.dragStartY;
                                                                if (dx * dx + dy * dy < 64) return;
                                                                overviewWindow.dragActive = true;
                                                            }
                                                            const p = mapToItem(overviewContent, mouse.x, mouse.y);
                                                            overviewWindow.dragX = p.x; overviewWindow.dragY = p.y;
                                                            const ws = overviewWindow.workspaceAt(p.x, p.y);
                                                            overviewWindow.hoverWorkspace = ws ? Number(ws.index) : -1;
                                                        }
                                                        onReleased: mouse => {
                                                            const p = mapToItem(overviewContent, mouse.x, mouse.y);
                                                            const ws = overviewWindow.workspaceAt(p.x, p.y);
                                                            const dragging = overviewWindow.dragActive;
                                                            const data = overviewWindow.dragWindow;
                                                            overviewWindow.dragActive = false;
                                                            overviewWindow.dragWindow = null;
                                                            overviewWindow.dragPreviewSource = "";
                                                            overviewWindow.hoverWorkspace = -1;
                                                            if (dragging && ws && data) root.service.moveWindow(data, ws);
                                                            else if (!dragging) root.service.activateWindow(tile.windowData);
                                                        }
                                                        onCanceled: {
                                                            overviewWindow.dragActive = false;
                                                            overviewWindow.dragWindow = null;
                                                            overviewWindow.dragPreviewSource = "";
                                                            overviewWindow.hoverWorkspace = -1;
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        StyledText {
                                            anchors.centerIn: parent
                                            visible: page.pageWindows.length === 0 && overviewWindow.progress > 0.35
                                            opacity: Math.max(0, Math.min(1, (overviewWindow.progress - 0.35) / 0.4))
                                            text: "No open windows"
                                            color: Theme.withAlpha("#d5e1ee", 0.72)
                                            font.pixelSize: 20 * overviewWindow.unit
                                            renderType: Text.CurveRendering
                                            renderTypeQuality: Text.VeryHighRenderTypeQuality
                                        }
                                    }
                                }
                            }
                        }
                    }

                    StyledText {
                        visible: root.service.lastError !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 62 * overviewWindow.unit
                        text: root.service.lastError
                        color: "#ffb4a9"
                    }
                }

                // ----------------------------------------------------------
                // 2. GNOME Workspace Thumbnail Strip (workspace preview only)
                // ----------------------------------------------------------
                Item {
                    id: workspaceStripHolder
                    readonly property real unit: overviewWindow.unit
                    readonly property real cardWidth: 56 * unit
                    readonly property real cardHeight: 31 * unit
                    readonly property real cardGap: 8 * unit
                    readonly property int workspaceCount: root.service.workspaces.length
                    readonly property int activeStripIndex: {
                        const number = root.service.activeWorkspaceNumber;
                        if (number > 0) {
                            for (let i = 0; i < workspaceCount; i++)
                                if (Number(root.service.workspaces[i].index) === number)
                                    return i;
                        }
                        for (let i = 0; i < workspaceCount; i++)
                            if (root.service.workspaces[i].active)
                                return i;
                        return 0;
                    }
                    readonly property int baseStripIndex:
                        overviewWindow.pagerBaseIndex >= 0
                            ? overviewWindow.pagerBaseIndex : activeStripIndex
                    readonly property real swipePosition: {
                        if (workspaceCount === 0)
                            return 0;
                        return Math.max(0, Math.min(workspaceCount - 1,
                            baseStripIndex + overviewWindow.pageOffset));
                    }
                    readonly property real selectionX: {
                        if (workspaceCount === 0)
                            return 0;
                        return swipePosition * (cardWidth + cardGap);
                    }
                    width: workspaceStrip.implicitWidth
                    height: workspaceStrip.implicitHeight
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: overviewWindow.stripTopY - 10 * unit * (1 - overviewWindow.progress)
                        - 42 * unit * overviewWindow.appPageProgress
                    opacity: Math.min(1, Math.max(0, (overviewWindow.progress - 0.15) * 2.0))
                        * Math.max(0, 1 - overviewWindow.appPageProgress * 1.65)
                    visible: opacity > 0.005
                    z: 20

                    Rectangle {
                        id: stripCardMask
                        width: workspaceStripHolder.cardWidth
                        height: workspaceStripHolder.cardHeight
                        radius: DesignSystem.chipRadius * overviewWindow.unit
                        visible: false
                        layer.enabled: overviewWindow.activeRender
                    }

                    Row {
                        id: workspaceStrip
                        width: implicitWidth
                        height: implicitHeight
                        spacing: workspaceStripHolder.cardGap
                        Repeater {
                            model: root.service.workspaces
                            delegate: Rectangle {
                                id: stripCard
                                required property var modelData
                                required property int index
                                readonly property var workspaceData: modelData
                                readonly property var cardWindows: (modelData?.windows || []).filter(w =>
                                    w.appId !== "dev.duxlabs.shell" && !w.minimized
                                    && w.width > 0 && w.height > 0)
                                readonly property bool target: overviewWindow.dragActive
                                    && overviewWindow.hoverWorkspace === Number(modelData.index)
                                readonly property bool staticActive: {
                                    const number = Number(modelData.index);
                                    if (root.service.activeWorkspaceNumber > 0)
                                        return number === root.service.activeWorkspaceNumber;
                                    return modelData.active;
                                }
                                width: workspaceStripHolder.cardWidth
                                height: workspaceStripHolder.cardHeight
                                radius: DesignSystem.chipRadius * overviewWindow.unit
                                color: DesignSystem.cardBg
                                border.width: ((staticActive && !root.service.workspaceSwipeVisible)
                                    || target ? 2 : 1) * overviewWindow.unit
                                border.color: target ? "#ffffff"
                                    : (staticActive && !root.service.workspaceSwipeVisible)
                                        ? Theme.primary : Theme.withAlpha("#ffffff", 0.2)
                                clip: true
                                opacity: Math.min(1,
                                    Math.max(0, (overviewWindow.progress - 0.12 * index) * 2.2))
                                scale: stripCard.target ? 1.18 : (overviewWindow.dragActive ? 1.06 : 1.0)
                                Behavior on scale {
                                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                }

                                Image {
                                    anchors.fill: parent
                                    source: overviewWindow.wallpaperSource
                                    sourceSize: Qt.size(Math.max(1, Math.round(stripCard.width * overviewWindow.dpr)),
                                        Math.max(1, Math.round(stripCard.height * overviewWindow.dpr)))
                                    fillMode: Image.PreserveAspectCrop
                                    cache: true
                                    opacity: stripCard.staticActive ? 0.9 : 0.55
                                    layer.enabled: overviewWindow.activeRender
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: stripCardMask
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1
                                    }
                                }

                                Repeater {
                                    model: stripCard.cardWindows
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property real rx: Math.max(0, Math.min(1,
                                            (modelData.x - overviewWindow.screenX) / overviewWindow.screenW))
                                        readonly property real ry: Math.max(0, Math.min(1,
                                            (modelData.y - overviewWindow.screenY) / overviewWindow.screenH))
                                        readonly property real rw: Math.max(0.08, Math.min(1 - rx,
                                            modelData.width / overviewWindow.screenW))
                                        readonly property real rh: Math.max(0.08, Math.min(1 - ry,
                                            modelData.height / overviewWindow.screenH))
                                        x: Math.round(rx * stripCard.width)
                                        y: Math.round(ry * stripCard.height)
                                        width: Math.max(3, Math.round(rw * stripCard.width))
                                        height: Math.max(2, Math.round(rh * stripCard.height))
                                        radius: 1.5
                                        color: modelData.focused
                                            ? Theme.withAlpha("#ffffff", 0.85)
                                            : Theme.withAlpha("#d8e3f3", 0.52)
                                        border.width: 0.5
                                        border.color: Theme.withAlpha("#0c1118", 0.65)
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.service.selectedWorkspaceIndex = stripCard.index
                                    onClicked: {
                                        if (root.service.appGridOpen)
                                            root.service.closeAppGrid();
                                        root.service.switchWorkspace(stripCard.workspaceData);
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: workspaceStripHolder.workspaceCount > 0
                            && root.service.workspaceSwipeVisible
                        x: workspaceStripHolder.selectionX
                        y: 0
                        width: workspaceStripHolder.cardWidth
                        height: workspaceStripHolder.cardHeight
                        radius: DesignSystem.chipRadius * overviewWindow.unit
                        color: Theme.withAlpha(Theme.primary, 0.16)
                        border.width: 2 * overviewWindow.unit
                        border.color: Theme.primary
                        z: 5
                    }
                }

                // ----------------------------------------------------------
                // 4. App List Page (compositor glass blur + search + ResultsList)
                // ----------------------------------------------------------
                FocusScope {
                    id: appPage
                    anchors.fill: parent
                    visible: overviewWindow.appPageProgress > 0.002
                    opacity: Math.max(0, Math.min(1, (overviewWindow.appPageProgress - 0.05) / 0.90))
                    y: 52 * overviewWindow.unit * (1 - overviewWindow.appPageProgress)
                    scale: 0.95 + 0.05 * overviewWindow.appPageProgress
                    transformOrigin: Item.Center
                    enabled: root.service.appGridOpen
                    focus: root.service.appGridOpen
                    z: 10

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            root.service.closeAppGrid();
                            event.accepted = true;
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.service.closeAppGrid()
                    }

                    Loader {
                        id: appPageLoader
                        anchors.fill: parent
                        asynchronous: true
                        active: overviewWindow.appPageWarmed
                        sourceComponent: appPageContent
                    }

                    Component {
                        id: appPageContent

                        Item {
                            id: appPageRoot
                            anchors.fill: parent
                            property int _lastCacheVersion: -1

                            function ensurePopulated() {
                                if (appController.searchMode !== "all") {
                                    appController.setMode("all", false, undefined, true);
                                    _lastCacheVersion = AppSearchService.cacheVersion;
                                    return;
                                }
                                if (appController.flatModel.length === 0
                                        || _lastCacheVersion !== AppSearchService.cacheVersion) {
                                    appController.performSearch();
                                    _lastCacheVersion = AppSearchService.cacheVersion;
                                }
                            }

                            function openEditMode(app) {
                            }

                            function applyPendingOrReset() {
                                const mode = root.service.pendingAppGridMode || "";
                                const query = root.service.pendingAppGridQuery || "";
                                root.service.pendingAppGridMode = "";
                                root.service.pendingAppGridQuery = "";
                                if (mode !== "") {
                                    appController.setMode(mode, false, undefined, true);
                                    _lastCacheVersion = AppSearchService.cacheVersion;
                                } else {
                                    ensurePopulated();
                                }
                                if (query !== "") {
                                    appSearch.text = query;
                                    appController.setSearchQuery(query);
                                } else if (appSearch.text !== "") {
                                    appSearch.text = "";
                                    appController.setSearchQuery("");
                                }
                                Qt.callLater(() => appSearch.forceActiveFocus());
                            }

                            Controller {
                                id: appController
                                active: root.service.overviewOpen || root.service.appGridOpen
                                retainResultsOnClose: true
                                onItemExecuted: root.service.close()
                                Component.onCompleted: {
                                    performSearch();
                                    appPageRoot._lastCacheVersion = AppSearchService.cacheVersion;
                                    if (root.service.appGridOpen)
                                        appPageRoot.applyPendingOrReset();
                                }
                            }

                            LauncherContextMenu {
                                id: appContextMenu
                                parent: appPageRoot
                                controller: appController
                                searchField: appSearch
                                parentHandler: appPageRoot
                                hostScreen: overviewWindow.screen
                            }

                            Connections {
                                target: appController
                                function onSearchQueryRequested(query) {
                                    appSearch.text = query;
                                }
                                function onFolderContextMenuRequested() {
                                    const item = appController.folderMemberAt(appController.folderSelectedIndex);
                                    if (!item || !appContextMenu.hasContextMenuActions(item))
                                        return;
                                    const scenePos = appPagedGrid.getSelectedItemPosition();
                                    const localPos = appPageRoot.mapFromItem(null, scenePos.x, scenePos.y);
                                    appContextMenu.show(localPos.x, localPos.y, item, true);
                                }
                            }

                            Connections {
                                target: root.service
                                function onOverviewOpenChanged() {
                                    if (root.service.overviewOpen)
                                        appPageRoot.ensurePopulated();
                                }
                                function onAppGridOpenChanged() {
                                    if (!root.service.appGridOpen) {
                                        appSourceFilter.close();
                                        appController.closeLauncherFolder();
                                        appController.clearSourceFilter();
                                        return;
                                    }
                                    if (appController.availableSources.length === 0)
                                        appController._rebuildAvailableSources();
                                    appPageRoot.applyPendingOrReset();
                                }
                                function onAppGridRequestTokenChanged() {
                                    if (!root.service.appGridOpen)
                                        return;
                                    appPageRoot.applyPendingOrReset();
                                }
                            }

                            Row {
                                id: appSearchRow
                                z: 50
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 56 * overviewWindow.unit
                                spacing: Theme.spacingS

                                LauncherSearchField {
                                    id: appSearch
                                    focus: true
                                    width: Math.min(
                                        Math.max(LauncherMetrics.minSearchWidth,
                                            appPageRoot.width - 2 * Theme.spacingL - (appSourceFilter.visible ? appSourceFilter.width + Theme.spacingS : 0)),
                                        LauncherMetrics.searchWidth)
                                    mode: appController.searchMode
                                    showModes: true
                                    onModeSelected: mode => {
                                        appSourceFilter.close();
                                        appController.setMode(mode);
                                        appSearch.forceActiveFocus();
                                    }
                                    placeholderText: I18n.tr("Search", "search field placeholder") + "…"
                                    textColor: Theme.onSurface
                                    font.pixelSize: Theme.fontSizeMedium
                                    ignoreUpDownKeys: true
                                    ignoreTabKeys: true
                                    onTextChanged: appController.setSearchQuery(text)
                                    Keys.onPressed: event => {
                                        const pagedApps = (appController.searchMode === "all"
                                            || appController.searchMode === "apps")
                                            && appController.searchQuery.length === 0;
                                        if (appController.activeFolderId) {
                                            if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Backspace && text.length === 0)) {
                                                appController.closeLauncherFolder();
                                                event.accepted = true;
                                                return;
                                            }
                                            if (appController.handleFolderKey(event)) {
                                                event.accepted = true;
                                                return;
                                            }
                                        }
                                        switch (event.key) {
                                        case Qt.Key_Escape:
                                            if (appSourceFilter.open) {
                                                appSourceFilter.close();
                                                event.accepted = true;
                                                return;
                                            }
                                            if (appController.clearSourceFilter()) {
                                                appPagedGrid.resetToFirstPage();
                                                event.accepted = true;
                                                return;
                                            }
                                            if (appController.clearPluginFilter()) {
                                                event.accepted = true;
                                                return;
                                            }
                                            root.service.closeAppGrid();
                                            event.accepted = true;
                                            return;
                                        case Qt.Key_Up:
                                        case Qt.Key_Down:
                                        case Qt.Key_PageUp:
                                        case Qt.Key_PageDown:
                                            if (pagedApps) {
                                                appPagedGrid.handleNavigationKey(event);
                                            } else {
                                                if (event.key === Qt.Key_Down) appController.selectNext();
                                                else if (event.key === Qt.Key_Up) appController.selectPrevious();
                                                else if (event.key === Qt.Key_PageDown) appController.selectPageDown(appResultsList.pageRows);
                                                else appController.selectPageUp(appResultsList.pageRows);
                                                event.accepted = true;
                                            }
                                            return;
                                        case Qt.Key_Left:
                                        case Qt.Key_Right:
                                            if (pagedApps) {
                                                appPagedGrid.handleNavigationKey(event);
                                            } else if (appController.getCurrentSectionViewMode() !== "list") {
                                                if (event.key === Qt.Key_Right)
                                                    I18n.isRtl ? appController.selectLeft() : appController.selectRight();
                                                else
                                                    I18n.isRtl ? appController.selectRight() : appController.selectLeft();
                                                event.accepted = true;
                                            }
                                            return;
                                        case Qt.Key_Return:
                                        case Qt.Key_Enter:
                                            appController.executeSelected(!!(event.modifiers & Qt.ControlModifier));
                                            event.accepted = true;
                                            return;
                                        case Qt.Key_Tab:
                                            appController.cycleMode(false);
                                            event.accepted = true;
                                            return;
                                        case Qt.Key_Backtab:
                                            appController.cycleMode(true);
                                            event.accepted = true;
                                            return;
                                        }
                                    }
                                }

                                SourceFilterDropdown {
                                    id: appSourceFilter
                                    visible: (appController.searchMode === "all" || appController.searchMode === "apps")
                                        && !appController.activePluginId
                                        && appController.availableSources.length > 1
                                    currentSource: appController.sourceFilter
                                    sourceOptions: appController.availableSources
                                    dismissParent: appPageRoot
                                    focusReturnTarget: appSearch
                                    onSourceSelected: sourceId => {
                                        appController.setSourceFilter(sourceId);
                                        appPagedGrid.resetToFirstPage();
                                    }
                                }
                            }

                            Item {
                                id: appResultsContainer
                                readonly property bool pagedApps: (appController.searchMode === "all"
                                    || appController.searchMode === "apps")
                                    && appController.searchQuery.length === 0
                                anchors.fill: parent
                                anchors.topMargin: appSearchRow.y + appSearchRow.height
                                    + 20 * overviewWindow.unit
                                anchors.bottomMargin: 24 * overviewWindow.unit

                                PagedAppsGrid {
                                    id: appPagedGrid
                                    anchors.fill: parent
                                    visible: appResultsContainer.pagedApps
                                    preloadAdjacentPages: overviewWindow.appPageProgress >= 0.99
                                    contentMaxWidth: LauncherMetrics.contentMaxWidth
                                    controller: appController
                                    columns: SettingsData.appLauncherGridColumns
                                    focusReturnTarget: appSearch
                                    glassHost: overviewWindow.contentItem
                                    glassScreen: modelData
                                    glassVisible: root.service.appGridOpen
                                        && overviewWindow.appPageProgress > 0.99
                                        && appResultsContainer.pagedApps
                                    customTextColor: overviewWindow.appListTextColor

                                    onItemRightClicked: (item, sceneX, sceneY) => {
                                        if (item && appContextMenu.hasContextMenuActions(item)) {
                                            const localPos = appPageRoot.mapFromItem(null, sceneX, sceneY);
                                            appContextMenu.show(localPos.x, localPos.y, item, false);
                                        }
                                    }
                                }

                                ResultsList {
                                    id: appResultsList
                                    width: Math.min(parent.width - 2 * Theme.spacingL,
                                        LauncherMetrics.contentMaxWidth)
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: !appResultsContainer.pagedApps
                                    resizing: false
                                    focusReturnTarget: appSearch
                                    controller: appController

                                    onItemRightClicked: (index, item, sceneX, sceneY) => {
                                        if (item && appContextMenu.hasContextMenuActions(item)) {
                                            const localPos = appPageRoot.mapFromItem(null, sceneX, sceneY);
                                            appContextMenu.show(localPos.x, localPos.y, item, false);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: dragGhost
                    visible: overviewWindow.dragActive && overviewWindow.dragWindow !== null
                    z: 100
                    readonly property real ghostW: 160 * overviewWindow.unit
                    readonly property real ghostH: Math.max(70 * overviewWindow.unit,
                        Math.min(130 * overviewWindow.unit,
                            ghostW / Math.max(0.65, overviewWindow.dragPreviewAspect)))
                    x: overviewWindow.dragX - width / 2
                    y: overviewWindow.dragY - height / 2
                    width: ghostW
                    height: ghostH
                    scale: overviewWindow.hoverWorkspace > 0 ? 0.62 : 0.94
                    Behavior on scale {
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 8 * overviewWindow.unit
                        color: DesignSystem.cardBg
                        border.width: 2
                        border.color: overviewWindow.hoverWorkspace > 0
                            ? Theme.primary : Theme.withAlpha("#ffffff", 0.5)
                        clip: true
                        opacity: 0.88

                        WindowPreviewItem {
                            id: dragLivePreview
                            anchors.fill: parent
                            identifier: String(overviewWindow.dragWindow?.identifier || "")
                            appId: String(overviewWindow.dragWindow?.appId || "")
                            windowTitle: String(overviewWindow.dragWindow?.title || "")
                            live: false
                        }
                        Image {
                            anchors.centerIn: parent
                            width: 36 * overviewWindow.unit
                            height: width
                            visible: !dragLivePreview.hasFrame
                            source: overviewWindow.dragAppIcon
                        }
                    }
                }
            }
        }
    }
}

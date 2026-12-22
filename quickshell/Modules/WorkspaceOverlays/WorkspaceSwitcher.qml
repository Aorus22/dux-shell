pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Design
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.Common
import qs.Services
import qs.Widgets

// GNOME-style workspace switch indicator.
//
// Keep the surface mapped with an empty mask so the first horizontal
// 3-finger swipe frame appears immediately (0 ms buffer-allocation delay).
// Selection tracks 1:1 during the gesture, then settles with GNOME's curve.
Scope {
    id: root

    readonly property var service: LabwcOverviewService
    readonly property var targetScreen: CompositorService.getFocusedScreen()

    Variants {
        model: root.targetScreen ? [root.targetScreen] : []

        PanelWindow {
            id: switcherWindow
            required property var modelData
            screen: modelData

            readonly property real dpr: modelData?.devicePixelRatio || 1
            readonly property real unit: Math.min((modelData?.width || 1280) / 1280,
                (modelData?.height || 720) / 720)
            readonly property real cardWidth: 56 * unit
            readonly property real cardHeight: 31 * unit
            readonly property real cardGap: 8 * unit
            readonly property real pillPad: 7 * unit
            readonly property real shadowBuffer: 10
            readonly property real screenW: Math.max(1, modelData?.width || 1920)
            readonly property real screenH: Math.max(1, modelData?.height || 1080)
            readonly property real screenX: Number(modelData?.x) || 0
            readonly property real screenY: Number(modelData?.y) || 0

            readonly property bool shown: root.service.workspaceSwipeVisible && !root.service.overviewOpen

            readonly property var workspaces: {
                const all = (WindowManager.windowsets || []).filter(ws => ws && ws.shouldDisplay !== false);
                return all.slice().sort((a, b) => {
                    const an = root.service.workspaceNumberFor(a);
                    const bn = root.service.workspaceNumberFor(b);
                    if (an > 0 && bn > 0 && an !== bn)
                        return an - bn;
                    const ac = a.coordinates || [];
                    const bc = b.coordinates || [];
                    for (let i = 0; i < Math.max(ac.length, bc.length); i++) {
                        const av = ac[i] ?? 0;
                        const bv = bc[i] ?? 0;
                        if (av !== bv)
                            return av - bv;
                    }
                    return 0;
                });
            }
            readonly property int count: workspaces.length
            readonly property int activeIndex: {
                for (let i = 0; i < workspaces.length; i++)
                    if (workspaces[i].active)
                        return i;
                return -1;
            }

            function snapshotForNumber(num) {
                const list = root.service.workspaces || [];
                for (let i = 0; i < list.length; i++) {
                    if (Number(list[i].index) === num)
                        return list[i];
                }
                return null;
            }

            property int swipeBaseIndex: -1
            Connections {
                target: root.service
                function onWorkspaceSwipeActiveChanged() {
                    if (root.service.workspaceSwipeActive)
                        switcherWindow.swipeBaseIndex =
                            Math.max(0, switcherWindow.activeIndex);
                }
            }

            readonly property real highlightPosition: {
                if (count === 0)
                    return 0;
                const gesture = root.service.workspaceSwipeActive
                    && switcherWindow.swipeBaseIndex >= 0;
                const base = gesture ? switcherWindow.swipeBaseIndex
                    : (activeIndex < 0 ? 0 : activeIndex);
                const offset = gesture
                    ? root.service.workspaceSwipeIndexOffset : 0;
                return Math.max(0, Math.min(count - 1, base + offset));
            }
            readonly property real highlightX: {
                if (count === 0)
                    return 0;
                const pos = highlightPosition;
                const step = cardWidth + cardGap;
                return pos * step;
            }

            readonly property string wallpaperSource: {
                const s = SessionData.getMonitorWallpaperImage(modelData?.name || "") || "";
                if (!s || s.startsWith("#"))
                    return "";
                return s.startsWith("file://") ? s : "file://" + s;
            }
            readonly property real rowWidth: Math.max(cardWidth,
                count * cardWidth + Math.max(0, count - 1) * cardGap)
            readonly property real contentWidth: rowWidth + pillPad * 2
            readonly property real contentHeight: cardHeight + pillPad * 2
            readonly property real topOffset: {
                const island = SettingsData.dankIslandEdgeOffset(modelData, "top");
                if (island > 0)
                    return island + Theme.spacingS;
                const bar = SettingsData.getPrimaryBarConfig?.() || null;
                if (!bar || !(bar.enabled ?? true) || !(bar.visible ?? true))
                    return Theme.spacingL;
                if ((bar.position ?? SettingsData.Position.Top) !== SettingsData.Position.Top)
                    return Theme.spacingL;
                return Theme.barHeight - 4 + (bar.spacing ?? 4) + Theme.spacingS;
            }

            visible: true
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "dms:labwc-workspace-switcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                top: true
                left: true
            }
            WlrLayershell.margins {
                left: Math.max(0, Theme.px(((modelData?.width || 1920) - contentWidth) / 2 - shadowBuffer, dpr))
                top: Math.max(0, Theme.px(topOffset - shadowBuffer, dpr))
            }
            implicitWidth: Theme.px(contentWidth + shadowBuffer * 2, dpr)
            implicitHeight: Theme.px(contentHeight + shadowBuffer * 2, dpr)

            Rectangle {
                id: strip
                x: shadowBuffer
                y: shadowBuffer + (switcherWindow.shown ? 0 : -6 * switcherWindow.unit)
                width: switcherWindow.contentWidth
                height: switcherWindow.contentHeight
                radius: PopoutMetrics.surfaceRadius * switcherWindow.unit
                color: PopoutMetrics.solidSurfaceColor
                border.width: 1
                border.color: PopoutMetrics.solidBorderColor
                visible: opacity > 0.005
                opacity: switcherWindow.shown ? 1 : 0
                scale: switcherWindow.shown ? 1 : 0.94
                transformOrigin: Item.Center

                Behavior on opacity {
                    NumberAnimation {
                        duration: switcherWindow.shown ? 190 : 210
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: switcherWindow.shown ? 200 : 210
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: 210
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
                    }
                }

                Item {
                    id: cardsArea
                    x: switcherWindow.pillPad
                    y: switcherWindow.pillPad
                    width: switcherWindow.rowWidth
                    height: switcherWindow.cardHeight

                    Rectangle {
                        id: cardMask
                        width: switcherWindow.cardWidth
                        height: switcherWindow.cardHeight
                        radius: DesignSystem.chipRadius * switcherWindow.unit
                        visible: false
                        layer.enabled: strip.visible
                    }

                    Row {
                        id: cardRow
                        anchors.fill: parent
                        spacing: switcherWindow.cardGap
                        Repeater {
                            model: switcherWindow.workspaces
                            delegate: Rectangle {
                                id: card
                                required property var modelData
                                required property int index
                                readonly property int wsNumber: root.service.workspaceNumberFor(modelData)
                                readonly property var wsSnapshot: switcherWindow.snapshotForNumber(wsNumber)
                                readonly property var wsWindows: (wsSnapshot?.windows || []).filter(w =>
                                    w.appId !== "dev.duxlabs.shell" && !w.minimized
                                    && w.width > 0 && w.height > 0)
                                readonly property bool isActive: modelData.active
                                width: switcherWindow.cardWidth
                                height: switcherWindow.cardHeight
                                radius: DesignSystem.chipRadius * switcherWindow.unit
                                color: DesignSystem.cardBg
                                border.width: 1
                                border.color: DesignSystem.borderColor
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: switcherWindow.wallpaperSource
                                    sourceSize: Qt.size(Math.max(1, Math.round(card.width * switcherWindow.dpr)),
                                        Math.max(1, Math.round(card.height * switcherWindow.dpr)))
                                    fillMode: Image.PreserveAspectCrop
                                    cache: true
                                    opacity: card.isActive ? 0.9 : 0.55
                                    layer.enabled: strip.visible
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: cardMask
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1
                                    }
                                }

                                // Miniature positions of actual windows on this workspace.
                                Repeater {
                                    model: card.wsWindows
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property real rx: Math.max(0, Math.min(1,
                                            (modelData.x - switcherWindow.screenX) / switcherWindow.screenW))
                                        readonly property real ry: Math.max(0, Math.min(1,
                                            (modelData.y - switcherWindow.screenY) / switcherWindow.screenH))
                                        readonly property real rw: Math.max(0.08, Math.min(1 - rx,
                                            modelData.width / switcherWindow.screenW))
                                        readonly property real rh: Math.max(0.08, Math.min(1 - ry,
                                            modelData.height / switcherWindow.screenH))
                                        x: Math.round(rx * card.width)
                                        y: Math.round(ry * card.height)
                                        width: Math.max(3, Math.round(rw * card.width))
                                        height: Math.max(2, Math.round(rh * card.height))
                                        radius: 1.5
                                        color: modelData.focused
                                            ? DesignSystem.textColor
                                            : DesignSystem.textMuted
                                        border.width: 0.5
                                        border.color: DesignSystem.borderStrong
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: selection
                        visible: switcherWindow.count > 0
                        x: switcherWindow.highlightX
                        y: -1
                        width: switcherWindow.cardWidth
                        height: switcherWindow.cardHeight + 2
                        radius: DesignSystem.chipRadius * switcherWindow.unit
                        color: Theme.withAlpha(Theme.primary, 0.16)
                        border.width: 2 * switcherWindow.unit
                        border.color: Theme.primary
                        z: 5

                        Behavior on x {
                            enabled: !root.service.workspaceSwipeActive
                            NumberAnimation {
                                duration: 280
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: [0.25, 0.72, 0.35, 1.0]
                            }
                        }
                    }
                }
            }
        }
    }
}

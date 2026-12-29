import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.Widgets

Item {
    id: root

    required property string pluginId
    required property var screen

    property string instanceId: ""
    property var instanceData: null
    property bool widgetEnabled: true

    readonly property bool showOnOverlay: instanceData?.config?.showOnOverlay ?? false
    readonly property bool showOnOverview: instanceData?.config?.showOnOverview ?? false
    readonly property bool showOnOverviewOnly: instanceData?.config?.showOnOverviewOnly ?? false
    readonly property bool overviewActive: CompositorService.supportsNativeOverview && CompositorService.overviewActiveForScreen(screen?.name ?? "")
    readonly property bool clickThrough: instanceData?.config?.clickThrough ?? false

    // [patch lokal] desktop widget blur
    // Kartu widget jadi kaca kalau blur aktif (saklar yang sama dengan bar/dock).
    readonly property bool blurRegionWanted: BlurService.enabled && contentShowing
    // [/patch lokal] desktop widget blur

    // Unmapping with the widget still in the last buffer leaves a stale image in
    // Hyprland's blur cache behind transparent tiled windows (#2955), so hide the
    // content, present a transparent frame, then unmap.
    readonly property bool contentShowing: widgetEnabled && content.activeComponent !== null && (!showOnOverviewOnly || overviewActive)
    property bool surfaceLingering: false
    property bool awaitingFrame: false

    function settlePendingFrame() {
        if (!awaitingFrame)
            return;
        awaitingFrame = false;
        DesktopWidgetRegistry.pendingRestores = Math.max(0, DesktopWidgetRegistry.pendingRestores - 1);
    }

    Component.onDestruction: settlePendingFrame()

    onContentShowingChanged: {
        if (contentShowing) {
            lingerTimer.stop();
            surfaceLingering = false;
            if (DesktopWidgetRegistry.restoring && !awaitingFrame && !frameGate.ready) {
                awaitingFrame = true;
                DesktopWidgetRegistry.pendingRestores += 1;
            }
            return;
        }
        settlePendingFrame();
        surfaceLingering = true;
        lingerTimer.restart();
    }

    Timer {
        id: lingerTimer
        interval: Timing.settleShort
        onTriggered: root.surfaceLingering = false
    }

    DesktopWidgetGeometry {
        id: geometry
        instanceId: root.instanceId
        instanceData: root.instanceData
        screen: root.screen
        minWidth: content.contentMinWidth
        minHeight: content.contentMinHeight
        forceSquare: content.contentForceSquare
    }

    PanelWindow {
        id: widgetWindow
        screen: root.screen
        visible: root.contentShowing || root.surfaceLingering
        color: "transparent"

        // [patch lokal] desktop widget blur
        BackgroundEffect.blurRegion: root.blurRegionWanted ? widgetBlurRegion : null

        /*
         * Seluas window widget. Compositor memakai alpha kartu sebagai bentuk
         * kaca, jadi region tidak perlu mengikuti radius kartu.
         */
        Region {
            id: widgetBlurRegion
            width: widgetWindow.width
            height: widgetWindow.height
        }

        onWidthChanged: {
            if (root.blurRegionWanted)
                widgetBlurRegion.changed();
        }
        onHeightChanged: {
            if (root.blurRegionWanted)
                widgetBlurRegion.changed();
        }
        // [/patch lokal] desktop widget blur

        Region {
            id: emptyMask
        }

        mask: root.clickThrough ? emptyMask : null

        WlrLayershell.namespace: "dms:desktop-widget:" + root.pluginId + (root.instanceId ? ":" + root.instanceId : "")
        WlrLayershell.layer: {
            if (root.showOnOverlay)
                return WlrLayer.Overlay;
            if (root.overviewActive && (root.showOnOverview || root.showOnOverviewOnly))
                return WlrLayer.Overlay;
            return WlrLayer.Bottom;
        }
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: {
            if (PopoutManager.screenshotActive)
                return WlrKeyboardFocus.None;
            if (content.acceptsKeyboardFocus)
                return WlrKeyboardFocus.OnDemand;
            return WlrKeyboardFocus.None;
        }

        anchors {
            left: true
            top: true
        }

        // [patch lokal] snow glass — headroom atas agar gundukan salju (y < 0) tidak terpotong batas window
        readonly property real snowTopPad: ((SettingsData.snowGlassEnabled ?? false) && (SettingsData.snowCapEnabled ?? true) && !(SettingsData.paperModeEnabled ?? false)) ? Math.ceil(Math.max(6.0, Math.min(18.0, (SettingsData.snowCapHeight ?? 8.0) * 1.15))) + 2 : 0

        WlrLayershell.margins {
            left: geometry.widgetX
            top: Math.max(0, geometry.widgetY - widgetWindow.snowTopPad)
        }

        implicitWidth: geometry.widgetWidth
        implicitHeight: geometry.widgetHeight + widgetWindow.snowTopPad

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: widgetWindow.snowTopPad
            enabled: CompositorService.desktopContextMenuEnabled
            acceptedButtons: Qt.RightButton
            onClicked: mouse => PopoutService.desktopMenu()?.openForWidget(root.screen, geometry.widgetX + mouse.x, geometry.widgetY + mouse.y, root.instanceId)
        }

        DesktopWidgetContent {
            id: content
            anchors.fill: parent
            anchors.topMargin: widgetWindow.snowTopPad
            active: root.widgetEnabled
            visible: root.contentShowing
            pluginId: root.pluginId
            instanceId: root.instanceId
            instanceData: root.instanceData
            screen: root.screen
            geometry: geometry
        }

        SurfaceFrameGate {
            id: frameGate
            surfaceVisible: root.contentShowing
            onReadyChanged: {
                if (ready)
                    root.settlePendingFrame();
            }
        }
    }
}

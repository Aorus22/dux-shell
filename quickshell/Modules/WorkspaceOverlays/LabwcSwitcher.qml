pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Design
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import LabwcCapture 1.0

// [local patch] Material 3 Expressive + Liquid Glass Alt+Tab window switcher.
// No outer container: window cards float directly centered on screen.
Scope {
    id: root
    readonly property var service: LabwcSwitcherService

    readonly property var targetScreen: {
        const screens = Quickshell.screens || [];
        const focusedName = LabwcOverviewService.focusedOutputName || "";
        return screens.find(s => s.name === focusedName) || screens[0] || null;
    }

    Variants {
        model: root.targetScreen ? [root.targetScreen] : []

        PanelWindow {
            id: switcherWindow
            required property var modelData
            screen: modelData
            color: "transparent"

            // Pre-map and keep the layer surface mapped with an empty mask so the
            // first and subsequent Alt+Tab presses incur zero buffer-allocation delay.
            visible: false
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            WlrLayershell.namespace: "dms:labwc-window-switcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: root.service.open
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            property real animProgress: root.service.open ? 1.0 : 0.0
            readonly property bool renderActive: root.service.open || animProgress > 0.005

            Behavior on animProgress {
                NumberAnimation {
                    duration: root.service.open ? 150 : 120
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.25, 0.72, 0.35, 1.0, 1.0, 1.0]
                }
            }

            Timer {
                id: prewarmSwitcherTimer
                interval: 450
                repeat: false
                running: !switcherWindow.visible
                onTriggered: switcherWindow.visible = true
            }

            mask: Region {
                item: root.service.open ? switcherInputMask : null
            }

            Item {
                id: switcherInputMask
                visible: false
                anchors.fill: parent
            }

            readonly property int itemSpacing: 12
            readonly property int itemCount: root.service.items.length
            readonly property int maxRowWidth: Math.max(240, Math.round((width > 0 ? width : (screen?.width || 1280)) * 0.90))
            // Shrink card width proportionally so 5-6 windows fit in a single row
            // without clipping; scroll only beyond ~7 windows.
            readonly property int itemWidth: {
                if (itemCount <= 0)
                    return 232;
                const fit = Math.floor((maxRowWidth - Math.max(0, itemCount - 1) * itemSpacing) / itemCount);
                return Math.max(176, Math.min(236, fit));
            }
            readonly property int itemHeight: Math.round(itemWidth * 0.76)
            readonly property int rowContentWidth: itemCount > 0
                ? itemCount * itemWidth + Math.max(0, itemCount - 1) * itemSpacing : itemWidth
            readonly property int viewportWidth: Math.min(rowContentWidth, maxRowWidth)

            function _onSwitcherOpened() {
                if (!switcherWindow.visible)
                    switcherWindow.visible = true;
                listFlick.contentX = 0;
                focusScope.forceActiveFocus();
                Qt.callLater(() => {
                    ensureSelectedVisible();
                    if (Theme.blurLayersActive)
                        blurRegion.changed();
                });
            }

            onViewportWidthChanged: Qt.callLater(ensureSelectedVisible)
            onRowContentWidthChanged: Qt.callLater(ensureSelectedVisible)

            function ensureSelectedVisible() {
                const maxScroll = Math.max(0, rowContentWidth - viewportWidth);
                if (itemCount <= 0 || maxScroll === 0) {
                    listFlick.contentX = 0;
                    return;
                }
                const idx = root.service.selectedIndex;
                const itemLeft = idx * (itemWidth + itemSpacing);
                const itemRight = itemLeft + itemWidth;
                let targetX = Math.max(0, Math.min(maxScroll, listFlick.contentX));
                if (itemLeft < targetX)
                    targetX = itemLeft;
                else if (itemRight > targetX + viewportWidth)
                    targetX = itemRight - viewportWidth;
                listFlick.contentX = Math.max(0, Math.min(maxScroll, targetX));
            }

            Connections {
                target: root.service
                function onOpenChanged() {
                    if (root.service.open)
                        switcherWindow._onSwitcherOpened();
                }
                function onSelectedIndexChanged() {
                    switcherWindow.ensureSelectedVisible();
                }
            }

            BackgroundEffect.blurRegion: (switcherWindow.visible && switcherWindow.renderActive && Theme.blurLayersActive && PopoutMetrics.blurAllowed)
                ? blurRegion : null

            Region {
                id: blurRegion
                x: stackContainer.x
                y: stackContainer.y
                width: switcherWindow.viewportWidth
                height: switcherWindow.itemHeight
                radius: PopoutMetrics.surfaceRadius
            }

            // Clicking outside the cards dismisses the switcher without changing focus.
            MouseArea {
                anchors.fill: parent
                visible: root.service.open
                enabled: root.service.open
                onClicked: root.service.cancel()
            }

            FocusScope {
                id: focusScope
                anchors.fill: parent
                focus: root.service.open
                visible: switcherWindow.renderActive

                Keys.onPressed: event => {
                    // Alt+Tab & Alt+Shift+Tab are handled in <1ms by aorus-labwc-overview-gestured;
                    // handle only arrow navigation, Enter/Space, Esc, and plain Tab here.
                    if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                            && !(event.modifiers & Qt.AltModifier)) {
                        if (event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier))
                            root.service.prev();
                        else
                            root.service.next();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                        root.service.next();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                        root.service.prev();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.service.commit();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        root.service.cancel();
                        event.accepted = true;
                    }
                }

                Keys.onReleased: event => {
                    if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) {
                        root.service.commit();
                        event.accepted = true;
                    }
                }

                // Floating group with no outer background card.
                Item {
                    id: stackContainer
                    anchors.centerIn: parent
                    width: switcherWindow.viewportWidth
                    height: switcherWindow.itemHeight

                    scale: 0.94 + 0.06 * switcherWindow.animProgress
                    opacity: switcherWindow.animProgress

                    Flickable {
                        id: listFlick
                        x: 0
                        y: 0
                        width: switcherWindow.viewportWidth
                        height: switcherWindow.itemHeight
                        contentWidth: switcherWindow.rowContentWidth
                        contentHeight: height
                        clip: switcherWindow.rowContentWidth > switcherWindow.viewportWidth
                        boundsBehavior: Flickable.StopAtBounds

                        Behavior on contentX {
                            NumberAnimation {
                                duration: 150
                                easing.type: Easing.OutCubic
                            }
                        }

                        Row {
                            spacing: switcherWindow.itemSpacing

                            Repeater {
                                model: root.service.items
                                delegate: Item {
                                    id: tile
                                    required property var modelData
                                    required property int index

                                    readonly property bool selected: index === root.service.selectedIndex
                                    readonly property bool isMinimized: modelData?.minimized === true
                                    readonly property string appId: String(modelData?.appId || "")
                                    readonly property var desktopEntry: DesktopEntries.heuristicLookup(Paths.moddedAppId(appId))
                                    readonly property string appIcon: Paths.getAppIcon(appId, desktopEntry)
                                    readonly property string rawTitle: String(modelData?.title || "")
                                    readonly property string windowIdentifier: root.service.identifierFor(modelData)
                                    readonly property string windowTitle: {
                                        const t = rawTitle.trim();
                                        return t !== "" ? t : (Paths.getAppName(appId, desktopEntry) || appId || "Window");
                                    }
                                    readonly property bool hasPreview: previewLive.hasFrame

                                    width: switcherWindow.itemWidth
                                    height: switcherWindow.itemHeight

                                    // Standalone Material 3 + Liquid Glass card.
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: PopoutMetrics.surfaceRadius
                                        color: !DesignSystem.material ? (tile.selected ? DesignSystem.cardBg : (tileMouse.containsMouse ? DesignSystem.cardHover : PopoutMetrics.solidSurfaceColor)) : tile.selected
                                            ? Theme.withAlpha(Theme.surfaceContainerHigh, Math.min(0.95, Theme.popupTransparency + 0.12))
                                            : (tileMouse.containsMouse
                                                ? Theme.withAlpha(Theme.surfaceContainer, Math.min(0.92, Theme.popupTransparency + 0.06))
                                                : Theme.withAlpha(Theme.surfaceContainer, Theme.popupTransparency))
                                        border.width: tile.selected ? 2 : 1
                                        border.color: !DesignSystem.material ? (tile.selected ? DesignSystem.cardBg : (tileMouse.containsMouse ? DesignSystem.cardHover : PopoutMetrics.solidSurfaceColor)) : tile.selected
                                            ? Theme.primary
                                            : PopoutMetrics.solidBorderColor

                                        // Subtle primary tint on the selected card.
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: parent.radius
                                            visible: tile.selected
                                            color: Theme.withAlpha(Theme.primary, 0.14)
                                        }
                                    }

                                    // Card header: app icon + window title.
                                    Row {
                                        id: cardHeader
                                        x: 12
                                        y: 10
                                        width: parent.width - 24
                                        height: 22
                                        spacing: 8

                                        Image {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 18
                                            height: 18
                                            source: tile.appIcon
                                            sourceSize: Qt.size(36, 36)
                                            smooth: true
                                            mipmap: true
                                        }

                                        StyledText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 26
                                            text: tile.windowTitle
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: tile.selected ? Font.Medium : Font.Normal
                                            color: tile.selected ? Theme.surfaceText : Theme.surfaceVariantText
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }
                                    }

                                    // Rounded thumbnail preview area.
                                    Rectangle {
                                        id: previewWell
                                        x: 10
                                        y: cardHeader.y + cardHeader.height + 8
                                        width: parent.width - 20
                                        height: parent.height - y - 10
                                        radius: DesignSystem.cardRadius
                                        color: DesignSystem.fieldBg
                                        border.width: 1
                                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)
                                        clip: true

                                        WindowPreviewItem {
                                            id: previewLive
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            identifier: tile.windowIdentifier
                                            appId: tile.appId
                                            windowTitle: tile.rawTitle
                                            live: root.service.open && !tile.isMinimized
                                                && switcherWindow.animProgress > 0.05
                                            targetFps: 24
                                            opacity: tile.hasPreview ? (tile.isMinimized ? 0.65 : 1.0) : 0.0
                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: 120
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }

                                        Image {
                                            anchors.centerIn: parent
                                            width: 44
                                            height: 44
                                            visible: !tile.hasPreview
                                            source: tile.appIcon
                                            sourceSize: Qt.size(88, 88)
                                            smooth: true
                                            mipmap: true
                                            opacity: tile.isMinimized ? 0.65 : 0.9
                                        }

                                        Rectangle {
                                            visible: tile.isMinimized
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 6
                                            width: badgeText.implicitWidth + 10
                                            height: 18
                                            radius: DesignSystem.chipRadius
                                            color: DesignSystem.cardBg
                                            border.width: 1
                                            border.color: Theme.withAlpha(Theme.outlineVariant, 0.6)

                                            StyledText {
                                                id: badgeText
                                                anchors.centerIn: parent
                                                text: I18n.tr("Minimized")
                                                font.pixelSize: Theme.fontSizeXSmall
                                                color: Theme.surfaceVariantText
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: tileMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.service.selectIndex(tile.index)
                                        onClicked: root.service.commitIndex(tile.index)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

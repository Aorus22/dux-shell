pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.DDash

Item {
    id: root

    required property var player
    property bool showLyrics: true
    property bool holdArt: false

    readonly property bool lyricsOpen: root.showLyrics && root.player.lyricsOpen
    readonly property bool lyricsReady: !LyricsService.controller.pending
    // The art stays up while lyrics first load, with the overlay's indicator on top. Once they have
    // shown, a reload on a track change keeps their place rather than flashing the art back in.
    property bool lyricsHeld: false
    readonly property bool lyricsShown: root.lyricsOpen && (lyricsReady || lyricsHeld)

    onLyricsOpenChanged: lyricsHeld = lyricsOpen && lyricsReady
    onLyricsReadyChanged: {
        if (lyricsReady && lyricsOpen)
            lyricsHeld = true;
    }
    readonly property bool animationsEnabled: !Theme.reduceMotion
    readonly property bool swapAnimated: animationsEnabled && !root.player.lyricsRestoring

    MediaArtSurface {
        id: surface

        readonly property real maxExtent: Math.min(parent.width, parent.height)
        readonly property real fitRatio: artStyle === "fit" ? artworkItem.aspectRatio : 1

        anchors.centerIn: parent
        width: fitRatio < 1 ? maxExtent * fitRatio : maxExtent
        height: fitRatio > 1 ? maxExtent / fitRatio : maxExtent
        artStyle: DesignSystem.tahoe ? "tahoe" : (root.player.options?.artStyle ?? MediaOptions.defaultArtStyle)
        playing: !!root.player.presentation?.playing
        live: root.player.live
        suspended: root.lyricsShown
        visible: opacity > 0
        opacity: root.lyricsShown ? 0 : 1
        scale: root.lyricsShown ? DashMetrics.mediaArtLyricsScale : 1

        Behavior on opacity {
            enabled: root.swapAnimated
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }

        Behavior on scale {
            enabled: root.swapAnimated
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveDefaultSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
            }
        }

        MediaArtwork {
            id: artworkItem

            anchors.fill: parent
            cornerRadius: 0
            fillMode: surface.artStyle === "fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            keepLoaded: Window.window?.visible ?? false
            freezePixelSize: root.lyricsShown
            placeholderIconSize: DashMetrics.mediaArtPlaceholderIcon
            artUrl: root.holdArt ? "" : root.player.presentation?.artUrl ?? ""
        }

        Loader {
            readonly property bool wantsAnimatedArt: surface.visible && surface.playing && root.player.live && AppleMusicArtService.animatedArtUrl !== ""

            anchors.fill: parent
            active: wantsAnimatedArt && MultimediaService.available
            source: "../../../Widgets/DAnimatedAlbumArt.qml"

            onWantsAnimatedArtChanged: {
                if (wantsAnimatedArt)
                    MultimediaService.ensureProbed();
            }
        }

        Rectangle {
            visible: DesignSystem.tahoe
            anchors.fill: parent
            radius: surface.radius
            color: "transparent"
            border.width: 1
            border.color: Theme.macGlassBorderColor
        }
    }

    // [local patch] Give the lyrics panel a clean card surface (no blurred album wallpaper behind it).
    Loader {
        anchors.fill: parent
        active: root.lyricsOpen
        opacity: root.lyricsOpen ? 1 : 0
        onLoaded: {
            if (root.player.ownsFocus())
                item.forceActiveFocus(Qt.PopupFocusReason);
        }

        sourceComponent: Item {
            id: lyricsHost
            anchors.fill: parent

            readonly property var ctrl: LyricsService.controller
            readonly property bool canSync: !!ctrl?.synced && (ctrl.lines?.length ?? 0) > 0 && ((ctrl.fileUrl ?? "") !== "" || (ctrl.url ?? "") !== "")
            readonly property bool syncing: ctrl?.syncing === true
            property bool syncMenuOpen: false

            HoverHandler {
                id: lyricsHover
            }

            LyricsOverlay {
                anchors.fill: parent
                player: root.player
                radius: DashMetrics.mediaInnerRadius
                backgroundColor: DesignSystem.tahoe ? Theme.macGlassControlFill : (DesignSystem.material ? Theme.surfaceContainerHigh : DesignSystem.cardBg)
            }

            Rectangle {
                anchors.fill: parent
                radius: DashMetrics.mediaInnerRadius
                color: "transparent"
                border.width: DashMetrics.cardBorderWidth
                border.color: DashMetrics.cardBorderColor
            }

            // [local patch] Manual sync button (left-click: Quick Sync, right-click: sync menu).
            Item {
                id: dashSyncButton

                z: 10
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: Theme.spacingS
                width: 28
                height: 28
                visible: lyricsHost.canSync && (lyricsHost.syncing || lyricsHost.syncMenuOpen || lyricsHover.hovered || dashSyncMouse.containsMouse)

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: (lyricsHost.syncing || lyricsHost.syncMenuOpen)
                        ? Theme.withAlpha(Theme.primary, 0.24)
                        : (dashSyncMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72))
                    border.width: Theme.layerOutlineWidth
                    border.color: (lyricsHost.syncing || lyricsHost.syncMenuOpen) ? Theme.withAlpha(Theme.primary, 0.5) : Theme.outlineVariant
                }

                DIcon {
                    id: dashSyncIcon
                    anchors.centerIn: parent
                    name: "sync"
                    size: 16
                    color: (lyricsHost.syncing || lyricsHost.syncMenuOpen) ? Theme.primary : Theme.surfaceVariantText

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 1100
                        loops: Animation.Infinite
                        running: lyricsHost.syncing
                        onRunningChanged: if (!running) dashSyncIcon.rotation = 0
                    }
                }

                MouseArea {
                    id: dashSyncMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        mouse.accepted = true;
                        if (mouse.button === Qt.RightButton) {
                            lyricsHost.syncMenuOpen = !lyricsHost.syncMenuOpen;
                        } else {
                            lyricsHost.syncMenuOpen = false;
                            lyricsHost.ctrl.forceAutoSync("quick");
                        }
                    }
                }
            }

            MouseArea {
                z: 49
                anchors.fill: parent
                visible: lyricsHost.syncMenuOpen
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: lyricsHost.syncMenuOpen = false
            }

            Rectangle {
                id: dashSyncMenu

                z: 50
                visible: lyricsHost.syncMenuOpen && lyricsHost.canSync
                anchors.top: dashSyncButton.bottom
                anchors.right: dashSyncButton.right
                anchors.topMargin: 4
                width: 174
                height: dashSyncMenuCol.implicitHeight + 12
                radius: DesignSystem.material ? 10 : DesignSystem.popupRadius
                color: DesignSystem.material ? Theme.surfaceContainerHighest : DesignSystem.popupBg
                border.width: DashMetrics.cardBorderWidth
                border.color: DashMetrics.cardBorderColor

                Column {
                    id: dashSyncMenuCol
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 2

                    Item {
                        width: parent.width
                        height: 20

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Sync"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.surfaceVariantText
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: lyricsHost.ctrl?.syncStatusLabel ?? "Default"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: Theme.primary
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 6
                        color: dashQuickMa.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.1) : "transparent"

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            spacing: 7
                            DIcon { name: "sync"; size: 14; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "Quick Sync"; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }

                        MouseArea {
                            id: dashQuickMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                lyricsHost.syncMenuOpen = false;
                                lyricsHost.ctrl.forceAutoSync("quick");
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 6
                        color: dashFullMa.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.1) : "transparent"

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            spacing: 7
                            DIcon { name: "graphic_eq"; size: 14; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "Full Sync"; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }

                        MouseArea {
                            id: dashFullMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                lyricsHost.syncMenuOpen = false;
                                lyricsHost.ctrl.forceAutoSync("full");
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        height: 28
                        spacing: 4

                        Rectangle {
                            width: (parent.width - 4) / 2
                            height: parent.height
                            radius: 6
                            color: dashMinusMa.containsMouse ? Theme.withAlpha(Theme.primary, 0.2) : Theme.withAlpha(Theme.surfaceText, 0.07)

                            Text {
                                anchors.centerIn: parent
                                text: "-0.5s"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: dashMinusMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: lyricsHost.ctrl.nudgeSyncOffset(-0.5)
                            }
                        }

                        Rectangle {
                            width: (parent.width - 4) / 2
                            height: parent.height
                            radius: 6
                            color: dashPlusMa.containsMouse ? Theme.withAlpha(Theme.primary, 0.2) : Theme.withAlpha(Theme.surfaceText, 0.07)

                            Text {
                                anchors.centerIn: parent
                                text: "+0.5s"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: dashPlusMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: lyricsHost.ctrl.nudgeSyncOffset(0.5)
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 6
                        color: dashResetMa.containsMouse ? Theme.withAlpha(Theme.error, 0.16) : "transparent"

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            spacing: 7
                            DIcon { name: "restart_alt"; size: 14; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "Reset Sync"; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }

                        MouseArea {
                            id: dashResetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                lyricsHost.syncMenuOpen = false;
                                lyricsHost.ctrl.resetSync();
                            }
                        }
                    }
                }
            }
        }

        Behavior on opacity {
            enabled: root.swapAnimated
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }
    }

    // Outside the overlay: focus navigation counts a focused child of that scope as the overlay itself.
    DIconButton {
        id: sourceButton

        readonly property string panelId: "lyrics"

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        visible: root.lyricsOpen && LyricsService.controller.found
        // Faded rather than hidden, so keyboard focus can still reach it.
        opacity: viewHover.hovered || visualFocus ? 1 : 0
        buttonSize: Theme.buttonHeightXS
        iconSize: Theme.iconSizeSmall
        variant: "tonal"
        iconName: "swap_horiz"
        containerColor: MediaAccentService.accentContainer
        contentColor: MediaAccentService.onAccentContainer
        focusRingColor: MediaAccentService.focusRing
        tooltipText: I18n.tr("Lyrics providers", "Lyrics source priority settings")
        onClicked: root.player.togglePanel(panelId, sourceButton)

        Behavior on opacity {
            enabled: root.animationsEnabled
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }
    }

    HoverHandler {
        id: viewHover
    }

    Binding {
        target: root.player
        when: root.showLyrics
        property: "lyricsSourceButton"
        value: sourceButton
        restoreMode: Binding.RestoreBindingOrValue
    }
}

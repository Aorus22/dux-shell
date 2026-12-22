pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.Modules.DDash
import "../../../DCommon/Common/FocusNavigation.js" as FocusNavigation

RowLayout {
    id: root

    required property var player
    required property var presentation
    property real buttonSize: Theme.buttonHeightM

    readonly property var focusTargets: [previousButton, playButton, nextButton]
    readonly property bool hasControls: !!presentation
    readonly property var pressSpring: Theme.springPreset("fast", Theme.expressiveDurations.expressiveFastSpatial)

    spacing: DesignSystem.tahoe ? Theme.spacingM : Theme.spacingS
    implicitHeight: root.buttonSize
    height: implicitHeight
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    Keys.onPressed: event => event.accepted = FocusNavigation.handleHorizontalKey(event, focusTargets, false)

    TransportButton {
        id: previousButton
        mediaAction: "previous"
        containerColor: DesignSystem.tahoe ? "transparent" : MediaAccentService.accentContainer
        contentColor: DesignSystem.tahoe ? DesignSystem.textColor : MediaAccentService.onAccentContainer
    }

    TransportButton {
        id: playButton
        mediaAction: "play"
        size: "m"
        weight: DesignSystem.material ? DashMetrics.mediaPlayWidthRatio : 1
        iconSize: Math.round(root.buttonSize * (DesignSystem.tahoe ? 34 : Theme.iconSizeLarge) / Theme.buttonHeightM)
        containerColor: DesignSystem.tahoe ? Theme.macGlassControlFill : (DesignSystem.material ? MediaAccentService.accentSecondaryContainer : DesignSystem.accentColor)
        contentColor: DesignSystem.tahoe ? DesignSystem.textColor : (DesignSystem.material ? MediaAccentService.onAccentSecondaryContainer : DesignSystem.onAccentColor)
    }

    TransportButton {
        id: nextButton
        mediaAction: "next"
        containerColor: DesignSystem.tahoe ? "transparent" : MediaAccentService.accentContainer
        contentColor: DesignSystem.tahoe ? DesignSystem.textColor : MediaAccentService.onAccentContainer
    }

    component TransportButton: MediaTransportButton {
        id: button

        property real weight: 1
        readonly property real targetWeight: weight * (pressed ? DashMetrics.mediaTransportPressScale : 1)

        player: root.player
        keepNavigation: true
        Layout.fillWidth: !DesignSystem.tahoe
        Layout.preferredWidth: DesignSystem.tahoe ? root.buttonSize : Theme.minimumTouchTargetSize * widthSpring.value
        Layout.minimumWidth: Theme.iconSizeMedium + Theme.spacingXS * 2
        Layout.alignment: Qt.AlignVCenter
        round: DesignSystem.tahoe && mediaAction === "play"
        buttonSize: root.buttonSize
        iconSize: Math.round(root.buttonSize * (DesignSystem.tahoe ? 24 : Theme.iconSize) / Theme.buttonHeightM)
        iconFilled: true
        radius: DesignSystem.tahoe ? height / 2 : (DesignSystem.material ? Theme.buttonRadius(width, height, buttonSize, pressed, true) : DesignSystem.controlRadiusFor(height, DesignSystem.pillControls))
        variant: DesignSystem.tahoe ? "standard" : "tonal"
        containerColor: DesignSystem.tahoe ? "transparent" : (DesignSystem.material ? MediaAccentService.accentSecondaryContainer : DesignSystem.controlFill)
        contentColor: DesignSystem.tahoe ? DesignSystem.textColor : (DesignSystem.material ? MediaAccentService.onAccentSecondaryContainer : DesignSystem.textColor)

        onTargetWeightChanged: widthSpring.retarget(targetWeight)

        SpringMotion {
            id: widthSpring
            enabled: DesignSystem.material && root.visible && root.player.live && !Theme.springMotionDisabled
            stiffness: root.pressSpring.stiffness
            damping: root.pressSpring.damping
            Component.onCompleted: snapTo(button.targetWeight)
        }
    }
}

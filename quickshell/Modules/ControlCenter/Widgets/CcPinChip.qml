import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.DCommon.Widgets
import qs.Widgets

Rectangle {
    id: root

    property bool pinned: false
    property bool iconOnly: true
    readonly property bool paperActive: CcMetrics.isPaper

    signal toggled

    readonly property color contentColor: enabled ? (pinned ? (CcMetrics.isMaterial ? Theme.onSecondaryContainer : CcMetrics.iconBoxActiveContent) : CcMetrics.tileInactiveSubtitle) : Theme.onSurface_38
    readonly property real restRadius: CcMetrics.isMaterial ? Math.min(pinned && Theme.shapeMorph ? Theme.cornerRadiusXL : Theme.cornerRadiusM, height / 2) : (CcMetrics.isPaper ? CcMetrics.controlRadius : height / 2)

    height: Theme.buttonHeightXS
    width: iconOnly ? height : content.implicitWidth + Theme.spacingM * 2
    radius: layer.pressed && Theme.shapeMorph ? Math.min(Theme.cornerRadiusS, height / 2) : restRadius
    color: paperActive ? "transparent" : (pinned ? (CcMetrics.isMaterial ? Theme.secondaryContainer : CcMetrics.iconBoxActiveColor) : "transparent")
    border.width: (pinned || paperActive) ? (pinned && !CcMetrics.isMaterial && !paperActive ? CcMetrics.surfaceBorderWidth : 0) : CcMetrics.surfaceBorderWidth
    border.color: pinned ? CcMetrics.iconBoxActiveBorderColor : CcMetrics.surfaceBorderColor

    PaperCutout {
        anchors.fill: parent
        visible: root.paperActive
        circular: root.iconOnly
        fillColor: root.pinned ? Theme.secondaryContainer : "transparent"
        outlined: !root.pinned
        stateColor: root.contentColor
        stateAlpha: layer.stateAlpha
        seed: 11
        z: -1
    }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: pinned ? I18n.tr("Pinned") : I18n.tr("Pin", "verb, keep an item pinned in place")

    Keys.onPressed: event => {
        if (!root.enabled)
            return;
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_Return:
        case Qt.Key_Enter:
            root.toggled();
            event.accepted = true;
            break;
        }
    }

    Behavior on radius {
        enabled: CcMetrics.animationsEnabled
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    Behavior on color {
        enabled: CcMetrics.animationsEnabled
        ColorAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }
    }

    FocusRing {}

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Theme.spacingS

        DIcon {
            name: "push_pin"
            size: Theme.chipIconSize
            color: root.contentColor
            filled: root.pinned
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            text: root.pinned ? I18n.tr("Pinned") : I18n.tr("Pin", "verb, keep an item pinned in place")
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Theme.fontWeightMedium
            color: root.contentColor
            visible: !root.iconOnly
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    StateLayer {
        id: layer
        paperMode: root.paperActive
        disabled: !root.enabled
        stateColor: root.contentColor
        cornerRadius: root.radius
        onClicked: root.toggled()
    }
}

import QtQuick
import qs.Common
import qs.DCommon.Design

Rectangle {
    id: root

    property real thickness: Math.min(width, height)
    property string style: "pills"
    property bool vertical: false
    property bool joinedStart: false
    property bool joinedEnd: false
    property bool pressed: false
    property real pressProgress: pressed ? 1 : 0
    property real joinedStartProgress: joinedStart ? 1 : 0
    property real joinedEndProgress: joinedEnd ? 1 : 0
    property real radiusOverride: -1
    readonly property bool mirrored: !vertical && LayoutMirroring.enabled
    readonly property real freeRadius: radiusOverride >= 0 ? radiusOverride : BarMetrics.cornerRadius(thickness, style, false, pressProgress)
    readonly property real joinedRadius: BarMetrics.cornerRadius(thickness, style, true, pressProgress)
    readonly property real startRadius: freeRadius + (joinedRadius - freeRadius) * (mirrored ? joinedEndProgress : joinedStartProgress)
    readonly property real endRadius: freeRadius + (joinedRadius - freeRadius) * (mirrored ? joinedStartProgress : joinedEndProgress)

    radius: freeRadius
    topLeftRadius: startRadius
    topRightRadius: vertical ? startRadius : endRadius
    bottomLeftRadius: vertical ? endRadius : startRadius
    bottomRightRadius: endRadius

    Behavior on pressProgress {
        enabled: DesignSystem.motionEnabled && !Theme.springMotionDisabled
        NumberAnimation {
            duration: DesignSystem.material ? Theme.expressiveDurations.expressiveFastSpatial : DesignSystem.animShort
            easing.type: Easing.BezierSpline
            easing.bezierCurve: DesignSystem.material ? Theme.expressiveCurves.expressiveFastSpatial : DesignSystem.emphasizedCurve
        }
    }

    Behavior on joinedStartProgress {
        enabled: DesignSystem.motionEnabled && !Theme.springMotionDisabled
        NumberAnimation {
            duration: DesignSystem.material ? Theme.expressiveDurations.expressiveFastSpatial : DesignSystem.animShort
            easing.type: Easing.BezierSpline
            easing.bezierCurve: DesignSystem.material ? Theme.expressiveCurves.expressiveFastSpatial : DesignSystem.emphasizedCurve
        }
    }

    Behavior on joinedEndProgress {
        enabled: DesignSystem.motionEnabled && !Theme.springMotionDisabled
        NumberAnimation {
            duration: DesignSystem.material ? Theme.expressiveDurations.expressiveFastSpatial : DesignSystem.animShort
            easing.type: Easing.BezierSpline
            easing.bezierCurve: DesignSystem.material ? Theme.expressiveCurves.expressiveFastSpatial : DesignSystem.emphasizedCurve
        }
    }
}

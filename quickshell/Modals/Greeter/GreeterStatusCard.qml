import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

Rectangle {
    id: root

    property int count: 0
    property string label: ""
    property string iconName: ""
    property color iconColor: Theme.surfaceText
    property color bgColor: Theme.floatingWindowNestedSurface
    property bool selected: false

    signal clicked

    height: Math.round(Theme.fontSizeMedium * 5)
    radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.cardRadius
    color: DesignSystem.material ? bgColor : DesignSystem.cardBg
    border.width: selected ? (DesignSystem.material ? Theme.outlineWidthFocused : DesignSystem.focusedBorderWidth) : (DesignSystem.material ? Theme.layerOutlineWidth : DesignSystem.borderWidth)
    border.color: selected ? iconColor : (DesignSystem.material ? Theme.outlineMedium : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor))
    scale: mouseArea.pressed ? DesignSystem.pressScale : 1

    Behavior on scale {
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    Behavior on border.width {
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastEffects
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Column {
        anchors.centerIn: parent
        spacing: Theme.spacingXS

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingS

            DIcon {
                name: root.iconName
                size: Theme.iconSize - 4
                color: root.iconColor
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: root.count.toString()
                font.pixelSize: Theme.fontSizeXLarge
                font.weight: DesignSystem.headerFontWeight
                color: root.iconColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        StyledText {
            text: root.label
            font.pixelSize: Theme.fontSizeSmall
            color: DesignSystem.textColor
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}

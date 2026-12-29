pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets

Row {
    id: root

    property string text: ""
    property string value: ""
    property color swatchColor: SystemMonitorStyle.accent
    property bool dashed: false

    spacing: Theme.spacingXS

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXXS

        Repeater {
            model: root.dashed ? 2 : 1

            Rectangle {
                width: root.dashed ? Theme.spacingS : Theme.spacingL
                height: Theme.outlineWidthFocused
                radius: SystemMonitorStyle.paper ? 0 : height / 2
                color: root.swatchColor
            }
        }
    }

    StyledText {
        text: root.text
        font.family: SystemMonitorStyle.dataFontFamily
        font.pixelSize: Theme.fontSizeSmall
        color: SystemMonitorStyle.textSecondary
    }

    NumericText {
        visible: text !== ""
        text: root.value
        font.family: SystemMonitorStyle.dataFontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: SystemMonitorStyle.paper ? Font.Bold : Theme.fontWeightMedium
        color: SystemMonitorStyle.textPrimary
    }
}

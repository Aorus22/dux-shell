import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets

Item {
    id: root

    property string text: ""
    property bool collapsed: true

    signal toggled

    width: parent?.width ?? 0
    height: collapseButton.height + Theme.spacingXS * 2

    Rectangle {
        anchors.fill: parent
        radius: SystemMonitorStyle.controlRadius
        color: "transparent"

        StateLayer {
            onClicked: root.toggled()
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        visible: SystemMonitorStyle.paper
        color: SystemMonitorStyle.paperRule
    }

    StyledText {
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        text: SystemMonitorStyle.paper ? root.text.toUpperCase() : root.text
        font.family: SystemMonitorStyle.dataFontFamily
        font.pixelSize: SystemMonitorStyle.paper ? Theme.fontSizeSmall : Theme.fontSizeMedium
        font.weight: SystemMonitorStyle.adwaita || SystemMonitorStyle.paper ? Font.DemiBold : Theme.fontWeightMedium
        color: SystemMonitorStyle.textPrimary
    }

    DActionButton {
        id: collapseButton
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingXS
        anchors.verticalCenter: parent.verticalCenter
        iconName: "expand_more"
        iconColor: SystemMonitorStyle.textSecondary
        rotation: root.collapsed ? 0 : 180
        tooltipText: root.collapsed ? I18n.tr("Expand") : I18n.tr("Collapse")
        onClicked: root.toggled()
    }
}

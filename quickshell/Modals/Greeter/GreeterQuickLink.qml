import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

Rectangle {
    id: root

    property string iconName: ""
    property string title: ""
    property bool isExternal: false

    signal clicked

    height: Math.round(Theme.fontSizeMedium * 3.1)
    radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.cardRadius
    color: DesignSystem.material ? Theme.floatingWindowNestedSurface : DesignSystem.cardBg
    border.width: DesignSystem.material ? Theme.layerOutlineWidth : DesignSystem.borderWidth
    border.color: DesignSystem.material ? Theme.outlineMedium : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor)

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: DesignSystem.material ? Theme.primary : DesignSystem.textColor
        opacity: mouseArea.containsMouse ? (DesignSystem.material ? 0.12 : DesignSystem.stateLayerHover) : 0
    }

    Row {
        anchors.centerIn: parent
        spacing: Theme.spacingS

        DIcon {
            name: root.iconName
            size: Theme.iconSizeSmall + 2
            color: DesignSystem.accentColor
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            text: root.title
            font.pixelSize: Theme.fontSizeSmall
            font.weight: DesignSystem.controlFontWeight
            color: DesignSystem.textColor
            anchors.verticalCenter: parent.verticalCenter
        }

        DIcon {
            visible: root.isExternal
            name: "open_in_new"
            size: Theme.iconSizeSmall - 2
            color: DesignSystem.material ? Theme.surfaceVariantText : DesignSystem.textMuted
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}

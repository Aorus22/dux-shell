import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

Rectangle {
    id: root

    property string iconName: ""
    property string title: ""
    property string description: ""

    signal clicked

    readonly property real iconContainerSize: Math.round(Theme.iconSize * 1.5)

    height: Math.round(Theme.fontSizeMedium * 4.5)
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
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Theme.spacingM
        spacing: Theme.spacingM

        Rectangle {
            width: root.iconContainerSize
            height: root.iconContainerSize
            radius: DesignSystem.material ? Math.round(root.iconContainerSize * 0.28) : DesignSystem.controlRadiusFor(root.iconContainerSize, false)
            color: DesignSystem.accentColor
            anchors.verticalCenter: parent.verticalCenter

            DIcon {
                anchors.centerIn: parent
                name: root.iconName
                size: Theme.iconSize - 4
                color: DesignSystem.material ? Theme.primaryText : DesignSystem.onAccentColor
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXXS
            width: parent.width - root.iconContainerSize - Theme.spacingM

            StyledText {
                text: root.title
                font.pixelSize: Theme.fontSizeSmall
                font.weight: DesignSystem.controlFontWeight
                color: DesignSystem.textColor
            }

            StyledText {
                text: root.description
                font.pixelSize: Theme.fontSizeXSmall
                color: DesignSystem.material ? Theme.surfaceVariantText : DesignSystem.textMuted
                width: parent.width
                elide: Text.ElideRight
            }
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

import QtQuick
import qs.DCommon.Design
import qs.Common
import qs.DCommon.Widgets

Column {
    id: root

    property string headerText: ""
    property string detailsText: ""
    // !TODO: plugin API only, popouts no longer draw a close button; drop once plugins stop setting it
    property bool showCloseButton: false
    property var closePopout: null
    property var parentPopout: null
    property alias headerActions: headerActionsLoader.sourceComponent

    readonly property int headerHeight: popoutHeader.visible ? popoutHeader.height : 0
    readonly property int detailsHeight: popoutDetails.visible ? popoutDetails.implicitHeight : 0

    spacing: 0

    Item {
        id: popoutHeader
        width: parent.width
        height: Math.max(DesignSystem.headerHeight, headerActionsLoader.implicitHeight)
        visible: headerText.length > 0

        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: DesignSystem.spacingS
            anchors.right: headerActionsLoader.left
            anchors.rightMargin: DesignSystem.spacingS
            horizontalAlignment: DesignSystem.titleAlignment
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
            text: root.headerText
            font.pixelSize: DesignSystem.fontSizeTitle
            font.weight: DesignSystem.headerFontWeight
            color: DesignSystem.textColor
        }

        Loader {
            id: headerActionsLoader
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    StyledText {
        id: popoutDetails
        width: parent.width
        leftPadding: DesignSystem.spacingS
        bottomPadding: DesignSystem.spacingS
        text: root.detailsText
        font.pixelSize: DesignSystem.fontSizeBody
        color: DesignSystem.textMuted
        visible: detailsText.length > 0
        wrapMode: Text.WordWrap
    }
}

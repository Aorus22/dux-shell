import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets

Item {
    id: root

    anchors.fill: parent
    visible: NotificationService.notifications.length === 0

    Column {
        anchors.centerIn: parent
        width: parent.width
        spacing: Theme.spacingM

        DIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !DesignSystem.tahoe
            name: "emoji_events"
            size: Theme.iconSizeLarge + Theme.spacingL
            color: DesignSystem.material ? Theme.onSurfaceVariant : DesignSystem.textMuted
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.tr("You're all caught up", "notification center empty state, no notifications left to read")
            font.pixelSize: DesignSystem.tahoe ? DesignSystem.fontSizeBody : Theme.fontSizeLarge
            color: DesignSystem.material ? Theme.onSurfaceVariant : DesignSystem.textMuted
            font.weight: DesignSystem.tahoe ? DesignSystem.bodyFontWeight : DesignSystem.material ? Theme.fontWeightMedium : DesignSystem.headerFontWeight
            horizontalAlignment: Text.AlignHCenter
        }
    }
}

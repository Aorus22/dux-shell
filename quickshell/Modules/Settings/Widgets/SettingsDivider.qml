import QtQuick
import qs.Common

Rectangle {
    property bool vertical: false

    width: vertical ? Theme.dividerWidth : parent?.width ?? 0
    height: vertical ? SettingsMetrics.splitDividerHeight : Theme.dividerWidth
    color: SettingsMetrics.groupDividerColor
    visible: !(parent?.isSettingsGroupHost ?? false)
    anchors.verticalCenter: vertical ? parent?.verticalCenter : undefined
}

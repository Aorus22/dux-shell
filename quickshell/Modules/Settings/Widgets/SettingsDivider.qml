import QtQuick
import qs.Common
import qs.Widgets

DDivider {
    height: vertical ? SettingsMetrics.splitDividerHeight : thickness
    color: SettingsMetrics.isMaterial ? Theme.outlineVariant : SettingsMetrics.groupDividerColor
    visible: !(parent?.isSettingsGroupHost ?? false)
    anchors.verticalCenter: vertical ? parent?.verticalCenter : undefined
}

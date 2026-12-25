import QtQuick
import qs.Modules.ControlCenter
import qs.Modules.Settings.Widgets

SettingsToggleRow {
    paddingH: CcMetrics.rowPaddingH
    paddingV: CcMetrics.rowPaddingV
    minHeight: CcMetrics.rowHeight
    rowColor: CcMetrics.isTahoe ? "transparent" : CcMetrics.rowColor
    iconBox: CcMetrics.isTahoe && iconName !== ""
    iconBoxColor: CcMetrics.isTahoe ? (checked ? Theme.primary : CcMetrics.iconBoxInactiveColor) : Theme.withAlpha(iconColor, Theme.tonalTintAlpha)
    iconBoxIconColor: CcMetrics.isTahoe ? (checked ? Theme.onPrimary : CcMetrics.tileInactiveIcon) : iconColor
}

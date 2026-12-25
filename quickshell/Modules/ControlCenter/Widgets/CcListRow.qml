import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.Modules.Settings.Widgets
import qs.DCommon.Design

SettingsRow {
    minHeight: CcMetrics.rowHeight
    paddingH: CcMetrics.rowPaddingH
    paddingV: CcMetrics.rowPaddingV
    rowColor: CcMetrics.isTahoe ? "transparent" : CcMetrics.rowColor
    borderWidth: CcMetrics.isTahoe ? 0 : (inGroup ? SettingsMetrics.groupEdgeWidth : Theme.layerOutlineWidth)
    selectedRowColor: CcMetrics.isTahoe ? CcMetrics.listActiveBg : SettingsMetrics.selectedRowColor
    selectedContentColor: CcMetrics.isTahoe ? CcMetrics.listActiveText : SettingsMetrics.selectedContentColor
    selectedSubtitleColor: CcMetrics.isTahoe ? CcMetrics.listActiveMuted : selectedContentColor
    topRadius: CcMetrics.isTahoe && active ? DesignSystem.navItemRadius : (isFirstInGroup ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius)
    bottomRadius: CcMetrics.isTahoe && active ? DesignSystem.navItemRadius : (isLastInGroup ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius)
    iconBox: CcMetrics.isTahoe && iconName !== ""
    iconBoxColor: CcMetrics.isTahoe ? (active ? Theme.primary : CcMetrics.iconBoxInactiveColor) : Theme.withAlpha(iconColor, Theme.tonalTintAlpha)
    iconBoxIconColor: CcMetrics.isTahoe ? (active ? Theme.onPrimary : CcMetrics.tileInactiveIcon) : iconColor
    iconColor: active ? (CcMetrics.isTahoe ? Theme.primary : (CcMetrics.isAdwaita || CcMetrics.isPaper ? Theme.primary : Theme.accentOnSelectedContainer)) : CcMetrics.tileInactiveIcon
}

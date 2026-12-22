import QtQuick
import qs.Common
import qs.Widgets
import "../utils/widgets.js" as WidgetUtils
import qs.Modules.ControlCenter

DGridEditChrome {
    id: root

    property var widgetData: ({})

    signal configRequested(var anchor)

    hasOptions: WidgetUtils.hasOptions(widgetData.id)
    removable: WidgetUtils.isRemovable(widgetData)
    removeIcon: CcMetrics.isAdwaita || CcMetrics.isPaper ? "close" : "remove"
    buttonSize: CcMetrics.isTahoe ? Math.max(Theme.iconSizeSmall + Theme.spacingXS, CcMetrics.editChromeButtonSize - 2) : CcMetrics.editChromeButtonSize
    hitOverflow: CcMetrics.gridGap / 2
    iconSize: CcMetrics.isTahoe ? Math.max(Theme.iconSizeSmall - Theme.spacingXS, PopoutMetrics.chromeIconSize - 1) : PopoutMetrics.chromeIconSize

    onOptionsRequested: anchor => root.configRequested(anchor)
}

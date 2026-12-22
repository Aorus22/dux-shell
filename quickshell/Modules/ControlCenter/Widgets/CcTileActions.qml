pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.Modules.ControlCenter

CcTileContent {
    id: root

    property var actions: []
    readonly property int capacity: Math.max(0, Math.floor((height + Theme.groupedListGap) / (CcMetrics.rowHeight + Theme.groupedListGap)))
    readonly property color actionRowColor: {
        if (root.bodyActive) {
            if (CcMetrics.isMaterial)
                return Theme.withAlpha(root.contentColor, 0.14);
            if (CcMetrics.isAdwaita)
                return Theme.withAlpha(root.contentColor, 0.12);
            if (CcMetrics.isPaper)
                return Theme.withAlpha(DesignSystem.textColor, 0.06);
        }
        if (CcMetrics.isMaterial)
            return Theme.foregroundColor(Theme.chipSurface);
        if (CcMetrics.isTahoe)
            return Theme.macGlassControlFill;
        if (CcMetrics.isPaper)
            return DesignSystem.cardBg;
        return CcMetrics.rowColor;
    }

    CcGroup {
        width: parent.width
        slotColor: root.actionRowColor

        Repeater {
            model: root.actions.slice(0, root.capacity)

            CcListRow {
                required property var modelData

                title: modelData.text
                singleLineTitle: true
                rowColor: root.actionRowColor
                titleColor: root.bodyActive && !CcMetrics.isPaper ? root.contentColor : (active ? (CcMetrics.isTahoe ? Theme.macGlassTextColor : Theme.surfaceText) : CcMetrics.tileInactiveContent)
                iconColor: {
                    if (root.bodyActive && !CcMetrics.isPaper)
                        return root.contentColor;
                    if (!active)
                        return CcMetrics.tileInactiveIcon;
                    if (CcMetrics.isTahoe && CcMetrics.tahoeSemantic)
                        return root.semanticAccent;
                    if (CcMetrics.isAdwaita || CcMetrics.isPaper)
                        return Theme.primary;
                    return Theme.accentOnSelectedContainer;
                }
                Accessible.role: modelData.active === undefined ? Accessible.Button : modelData.toggle ? Accessible.CheckBox : Accessible.RadioButton
                Accessible.checkable: modelData.active !== undefined
                Accessible.checked: active
                Accessible.onToggleAction: {
                    if (enabled)
                        modelData.trigger();
                }
                iconName: modelData.icon || ""
                active: modelData.active ?? false
                enabled: modelData.enabled !== false
                clickable: true
                paddingH: Theme.spacingM
                onClicked: modelData.trigger()
            }
        }
    }
}

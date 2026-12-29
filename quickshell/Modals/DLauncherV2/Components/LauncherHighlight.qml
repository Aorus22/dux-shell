import QtQuick
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

DListHighlight {
    // Cards keep their translucent surface: selection is a tint and a thin ring, not an opaque fill
    property bool ring: false
    readonly property color selectionColor: ring ? Theme.primaryHoverLight : (DesignSystem.material ? Style.selectedContainer : DesignSystem.selectedFill)
    color: selectionColor
    radius: ring ? Theme.cornerRadiusXL : Style.groupedListInnerRadius
    border.width: ring ? Theme.outlineWidth : 0
    border.color: Theme.primary
}

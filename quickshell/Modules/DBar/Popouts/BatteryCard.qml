import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

DCard {
    // Only the outer card draws a surface; cards inside it are unframed.
    property bool framed: false
    readonly property color frameColor: DesignSystem.material ? surfaceColor : (DesignSystem.tahoe ? Theme.macGlassControlFill : DesignSystem.cardBg)

    pad: framed ? BatteryPopoutMetrics.pad : 0
    // Paper cards draw a hard shadow, so an unframed one still has to cover it.
    color: framed || DesignSystem.paper ? frameColor : "transparent"
    border.width: framed ? (DesignSystem.material ? Theme.layerOutlineWidth : DesignSystem.borderWidth) : 0
    border.color: DesignSystem.material ? Theme.outlineMedium : (DesignSystem.tahoe ? Theme.macGlassBorderColor : DesignSystem.borderColor)
}

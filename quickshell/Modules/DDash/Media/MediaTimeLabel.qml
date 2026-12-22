import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

NumericText {
    color: DesignSystem.tahoe ? DesignSystem.textMuted : Theme.onSurfaceVariant
    font.pixelSize: Theme.fontSizeSmall
    font.weight: DesignSystem.tahoe ? Font.Normal : Theme.fontWeightMedium
}

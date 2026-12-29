pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets

// Health, capacity and power side by side in one card, for every style but Material.
BatteryCard {
    id: root

    property var model: []
    property bool active: false

    framed: true
    pad: 0
    height: row.height
    visible: model.length > 0
    restRadius: DesignSystem.groupedListOuterRadius
    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    Row {
        id: row
        width: parent.width

        Repeater {
            model: root.model

            Item {
                id: tile

                required property var modelData
                required property int index
                readonly property bool gauged: (modelData.ratio ?? -1) >= 0
                readonly property color ink: modelData.bad ? Theme.error : (gauged || !DesignSystem.tahoeSemantic ? Theme.primary : DesignSystem.textMuted)

                width: row.width / Math.max(1, root.model.length)
                height: column.implicitHeight + Theme.spacingM * 2
                Accessible.role: Accessible.StaticText
                Accessible.name: modelData.label + ": " + modelData.value

                Rectangle {
                    visible: tile.index < root.model.length - 1
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: DesignSystem.dividerWidth
                    height: parent.height - Theme.spacingS * 2
                    color: DesignSystem.dividerColor
                }

                Column {
                    id: column
                    anchors.centerIn: parent
                    width: parent.width - Theme.spacingS * 2
                    spacing: Theme.spacingXS

                    DRingGauge {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Theme.buttonHeightXS
                        height: width
                        value: tile.modelData.ratio ?? -1
                        strokeWidth: Theme.outlineWidthFocused + Theme.dividerWidth
                        trackGap: Theme.spacingXXS
                        ringColor: tile.ink
                        animated: root.active

                        DIcon {
                            anchors.centerIn: parent
                            name: tile.modelData.icon
                            size: tile.gauged ? Theme.iconSizeSmall : Theme.iconSize
                            color: tile.ink
                        }
                    }

                    StyledText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.value
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: DesignSystem.controlFontWeight
                        color: tile.modelData.bad ? Theme.error : DesignSystem.textColor
                        elide: Text.ElideRight
                    }

                    StyledText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.label
                        font.pixelSize: Theme.fontSizeSmall
                        color: DesignSystem.textMuted
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}

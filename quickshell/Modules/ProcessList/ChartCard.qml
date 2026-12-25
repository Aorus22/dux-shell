pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

Rectangle {
    id: root

    property string label: ""
    property string valueText: ""
    property string secondaryLabel: ""
    property string secondaryValueText: ""
    property var values: []
    property var secondaryValues: []
    property real maximum: 0
    property string maximumText: ""
    property int historyLength: 0
    property real chartHeight: Theme.listItemHeight * 2
    property color cardColor: SystemMonitorStyle.cardBg
    property bool compact: false
    readonly property real padding: compact ? 0 : (SystemMonitorStyle.tahoe ? 14 : Theme.spacingL)

    readonly property bool hasSecondary: secondaryLabel !== ""
    readonly property int spanSeconds: Math.round((historyLength > 0 ? historyLength : DgopService.historySize) * DgopService.updateInterval / 1000)

    implicitHeight: content.implicitHeight + padding * 2
    radius: SystemMonitorStyle.cardRadius
    color: SystemMonitorStyle.paper ? SystemMonitorStyle.paperCard : (SystemMonitorStyle.tahoe ? SystemMonitorStyle.cardBg : (SystemMonitorStyle.adwaita ? SystemMonitorStyle.cardBg : cardColor))
    border.width: !compact && (SystemMonitorStyle.adwaita || SystemMonitorStyle.tahoe || SystemMonitorStyle.paper) ? 1 : 0
    border.color: SystemMonitorStyle.borderColor

    Column {
        id: content
        x: root.padding
        y: root.padding
        width: parent.width - root.padding * 2
        spacing: Theme.spacingS

        Item {
            width: parent.width
            height: legendRow.implicitHeight

            Row {
                id: legendRow
                spacing: Theme.spacingL

                LegendItem {
                    text: SystemMonitorStyle.paper ? root.label.toUpperCase() : root.label
                    value: root.compact ? "" : root.valueText
                    swatchColor: SystemMonitorStyle.accent
                }

                LegendItem {
                    visible: root.hasSecondary
                    text: SystemMonitorStyle.paper ? root.secondaryLabel.toUpperCase() : root.secondaryLabel
                    value: root.compact ? "" : root.secondaryValueText
                    swatchColor: SystemMonitorStyle.accentSecondary
                    dashed: true
                }
            }

            StyledText {
                anchors.right: parent.right
                anchors.verticalCenter: legendRow.verticalCenter
                visible: !root.compact && root.maximumText !== ""
                text: I18n.tr("Max %1", "chart axis maximum, %1 is a value like 12 MB/s").arg(root.maximumText)
                font.family: SystemMonitorStyle.dataFontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.features: {
                    "tnum": 1
                }
                color: SystemMonitorStyle.textSecondary
            }
        }

        MetricChart {
            width: parent.width
            height: root.chartHeight
            values: root.values
            secondaryValues: root.hasSecondary ? root.secondaryValues : []
            maximum: root.maximum
            historyLength: root.historyLength
        }

        Item {
            width: parent.width
            height: axisStart.implicitHeight
            visible: !root.compact

            StyledText {
                id: axisStart
                text: root.spanSeconds % 60 === 0 ? I18n.tr("%1 min").arg(root.spanSeconds / 60) : I18n.tr("%1 seconds").arg(root.spanSeconds)
                font.family: SystemMonitorStyle.dataFontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: SystemMonitorStyle.textSecondary
            }

            StyledText {
                anchors.right: parent.right
                text: I18n.tr("now")
                font.family: SystemMonitorStyle.dataFontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: SystemMonitorStyle.textSecondary
            }
        }
    }

    component LegendItem: Row {
        id: legendItem

        property string text: ""
        property string value: ""
        property color swatchColor: SystemMonitorStyle.accent
        property bool dashed: false

        spacing: Theme.spacingXS

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXXS

            Repeater {
                model: legendItem.dashed ? 2 : 1

                Rectangle {
                    width: legendItem.dashed ? Theme.spacingS : Theme.spacingL
                    height: Theme.outlineWidthFocused
                    radius: SystemMonitorStyle.paper ? 0 : height / 2
                    color: legendItem.swatchColor
                }
            }
        }

        StyledText {
            text: legendItem.text
            font.family: SystemMonitorStyle.dataFontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: SystemMonitorStyle.textSecondary
        }

        NumericText {
            visible: text !== ""
            text: legendItem.value
            font.family: SystemMonitorStyle.dataFontFamily
            font.pixelSize: Theme.fontSizeSmall
            font.weight: SystemMonitorStyle.paper ? Font.Bold : Theme.fontWeightMedium
            color: SystemMonitorStyle.textPrimary
        }
    }
}

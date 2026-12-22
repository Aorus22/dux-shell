pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets

// One view at a time: owner filters persist in CacheData; Online lists every connected process.
Item {
    id: root

    readonly property var types: CacheData.processFilterTypes
    readonly property var labels: [I18n.tr("All"), I18n.tr("User", "noun, process filter and fallback display name"), I18n.tr("System"), I18n.tr("Online", "process filter: only processes with internet connections")]
    readonly property int filterIndex: ProcessListMetrics.onlineOnly ? 3 : types.length === 1 ? (types[0] === "user" ? 1 : 2) : 0
    readonly property real singleRowWidth: SystemMonitorStyle.material ? materialChips.singleRowWidth : styledWrap.implicitWidth

    function selectFilter(index) {
        ProcessListMetrics.onlineOnly = index === 3;
        CacheData.set("processFilterTypes", index === 1 ? ["user"] : index === 2 ? ["system"] : ["user", "system"]);
    }

    implicitWidth: singleRowWidth
    implicitHeight: SystemMonitorStyle.material ? materialChips.implicitHeight : styledWrap.implicitHeight

    DFilterChips {
        id: materialChips
        visible: SystemMonitorStyle.material
        width: root.width
        model: root.labels
        currentIndex: root.filterIndex
        onSelectionChanged: index => root.selectFilter(index)
        showCounts: false
        chipPadding: Theme.spacingM
    }

    onFilterIndexChanged: materialChips.currentIndex = filterIndex

    // Adwaita: linked flat buttons; Tahoe: glass segmented pill; Paper: ink-underlined index tags.
    Rectangle {
        id: styledWrap
        visible: !SystemMonitorStyle.material
        implicitHeight: SystemMonitorStyle.filterHeight
        implicitWidth: chipRow.implicitWidth + (SystemMonitorStyle.tahoe ? 4 : (SystemMonitorStyle.paper ? 0 : 2))
        radius: SystemMonitorStyle.tahoe ? height / 2 : (SystemMonitorStyle.adwaita ? SystemMonitorStyle.controlRadius : 0)
        color: SystemMonitorStyle.paper ? "transparent" : (SystemMonitorStyle.tahoe ? Theme.macGlassTrackFill : SystemMonitorStyle.controlFill)
        border.width: SystemMonitorStyle.paper ? 0 : 1
        border.color: SystemMonitorStyle.borderColor

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: SystemMonitorStyle.paper ? Theme.spacingXS : (SystemMonitorStyle.tahoe ? 2 : 0)

            Repeater {
                model: root.labels

                Item {
                    id: chip
                    required property string modelData
                    required property int index
                    readonly property bool selected: root.filterIndex === index

                    height: SystemMonitorStyle.paper ? 28 : (styledWrap.height - (SystemMonitorStyle.tahoe ? 4 : 2))
                    width: Math.max(SystemMonitorStyle.paper ? 46 : 48, chipText.implicitWidth + (SystemMonitorStyle.paper ? 16 : 20))

                    Rectangle {
                        anchors.fill: parent
                        visible: !SystemMonitorStyle.paper
                        radius: SystemMonitorStyle.tahoe ? height / 2 : (SystemMonitorStyle.adwaita ? SystemMonitorStyle.controlRadius - 1 : 0)
                        color: chip.selected
                            ? (SystemMonitorStyle.tahoe ? Theme.macGlassControlFillStrong : SystemMonitorStyle.selectedBg)
                            : (chipMouse.containsMouse ? SystemMonitorStyle.controlHoverFill : "transparent")
                        border.width: chip.selected && SystemMonitorStyle.tahoe ? 1 : 0
                        border.color: SystemMonitorStyle.borderColor

                        Behavior on color {
                            ColorAnimation { duration: 100 }
                        }
                    }

                    // Paper highlighter wash + ink underline on active tag.
                    Rectangle {
                        anchors.fill: parent
                        visible: SystemMonitorStyle.paper
                        radius: 1
                        color: chip.selected ? SystemMonitorStyle.paperHighlight : (chipMouse.containsMouse ? SystemMonitorStyle.controlHoverFill : "transparent")
                        border.width: chip.selected ? 1 : 0
                        border.color: SystemMonitorStyle.paperInkLine
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 2
                        visible: SystemMonitorStyle.paper && chip.selected
                        color: SystemMonitorStyle.paperChartInk
                    }

                    // Subtle vertical divider between adjacent inactive Adwaita linked segments.
                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height - 12
                        width: 1
                        visible: SystemMonitorStyle.adwaita && chip.index > 0 && !chip.selected && root.filterIndex !== chip.index - 1
                        color: SystemMonitorStyle.dividerColor
                    }

                    StyledText {
                        id: chipText
                        anchors.centerIn: parent
                        text: chip.modelData
                        font.family: SystemMonitorStyle.dataFontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: chip.selected ? Font.DemiBold : Font.Normal
                        color: chip.selected ? SystemMonitorStyle.textPrimary : SystemMonitorStyle.textSecondary
                    }

                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectFilter(chip.index)
                    }
                }
            }
        }
    }
}

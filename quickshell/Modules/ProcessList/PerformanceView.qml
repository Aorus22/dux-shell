pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Modules.Settings.Widgets

Item {
    id: root

    readonly property bool isFloatingWindowSurface: true

    property string currentKey: "cpu"
    property bool showHidden: false

    function scrollToTop() {
        const flick = pane.item as DevicePane;
        if (flick)
            flick.contentY = 0;
    }

    readonly property var allDevices: SysmonService.devices({
        showHidden: true
    })
    readonly property int hiddenCount: allDevices.filter(e => e.hidden).length

    readonly property var railModel: allDevices.filter(e => root.showHidden || !e.hidden).map(e => Object.assign({}, e, SysmonService.summary(e)))

    readonly property var activeEntry: railModel.find(e => e.key === currentKey) ?? railModel[0]
    readonly property string activeKey: activeEntry.key
    onActiveKeyChanged: scrollToTop()

    function revealCurrent() {
        if (allDevices.find(e => e.key === currentKey)?.hidden)
            showHidden = true;
    }

    onCurrentKeyChanged: revealCurrent()
    Component.onCompleted: revealCurrent()

    Ref {
        service: DgopService
        modules: ["cpu", "memory", "system", "disk-rate", "net-rate", "diskmounts", "gpu", "memory-modules"]
        active: root.visible
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: SystemMonitorStyle.material ? Theme.spacingL : 0

        // Material expressive dashboard: clickable rounded KPI summary cards.
        RowLayout {
            id: materialKpiStrip
            visible: SystemMonitorStyle.material
            Layout.fillWidth: true
            spacing: Theme.spacingM

            Repeater {
                model: {
                    const list = root.railModel ?? [];
                    const cpu = list.find(e => e.key === "cpu");
                    const mem = list.find(e => e.key === "memory");
                    const disk = list.find(e => e.key.startsWith("disk:"));
                    const net = list.find(e => e.key.startsWith("net:"));
                    return [cpu, mem, disk, net].filter(e => e);
                }

                Rectangle {
                    id: kpiCard
                    required property var modelData
                    readonly property bool active: root.activeKey === modelData.key

                    Layout.fillWidth: true
                    Layout.preferredHeight: 92
                    radius: Theme.cornerRadiusXL
                    color: active ? Theme.primaryContainer : Theme.surfaceContainerHigh
                    border.width: active ? 1 : Theme.layerOutlineWidth
                    border.color: active ? Theme.primary : Theme.outlineMedium

                    Behavior on color {
                        ColorAnimation { duration: 120 }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.currentKey = kpiCard.modelData.key
                    }

                    MetricChart {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: Theme.spacingS
                        anchors.rightMargin: Theme.spacingS
                        anchors.bottomMargin: Theme.spacingXS
                        height: 36
                        compact: true
                        values: kpiCard.modelData.values ?? []
                        secondaryValues: kpiCard.modelData.secondaryValues ?? []
                        color: kpiCard.active ? Theme.onPrimaryContainer : Theme.primary
                        secondaryColor: kpiCard.active ? Theme.onPrimaryContainer : Theme.tertiary
                        maximum: kpiCard.modelData.maximum ?? 0
                        historyLength: DgopService.historySize
                    }

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingM
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spacingXS

                            DeviceIcon {
                                name: kpiCard.modelData.icon ?? ""
                                size: Theme.iconSizeSmall
                                color: kpiCard.active ? Theme.onPrimaryContainer : Theme.primary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: kpiCard.modelData.name ?? ""
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Theme.fontWeightMedium
                                color: kpiCard.active ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                                elide: Text.ElideRight
                            }
                        }

                        NumericText {
                            Layout.fillWidth: true
                            text: kpiCard.modelData.value ?? "—"
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: kpiCard.active ? Theme.onPrimaryContainer : Theme.surfaceText
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: SystemMonitorStyle.material ? Theme.spacingXL : 0

            Rectangle {
                Layout.preferredWidth: SystemMonitorStyle.sidebarWidth
                Layout.fillHeight: true
                Layout.leftMargin: SystemMonitorStyle.tahoe ? 10 : 0
                Layout.rightMargin: 0
                Layout.topMargin: SystemMonitorStyle.tahoe ? 10 : 0
                Layout.bottomMargin: SystemMonitorStyle.tahoe ? 10 : 0
                color: SystemMonitorStyle.adwaita ? SystemMonitorStyle.sidebarBg : "transparent"

                DeviceRail {
                    anchors.fill: parent
                    model: root.railModel
                    currentKey: root.activeKey
                    historyLength: DgopService.historySize
                    hiddenCount: root.hiddenCount
                    showHidden: root.showHidden
                    onSelected: key => root.currentKey = key
                    onShowHiddenToggled: {
                        root.showHidden = !root.showHidden;
                        root.currentKey = root.activeKey;
                    }
                }
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                visible: SystemMonitorStyle.adwaita || SystemMonitorStyle.paper
                color: SystemMonitorStyle.borderColor
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: SystemMonitorStyle.tahoe ? 10 : 0
                radius: SystemMonitorStyle.material ? SettingsMetrics.paneRadius : (SystemMonitorStyle.tahoe ? SystemMonitorStyle.paneRadius : 0)
                color: SystemMonitorStyle.material ? SettingsMetrics.paneColor : SystemMonitorStyle.contentBg
                border.width: SystemMonitorStyle.tahoe ? 1 : (SystemMonitorStyle.material ? Theme.layerOutlineWidth : 0)
                border.color: SystemMonitorStyle.borderColor
                clip: true

                DevicePaneLoader {
                    id: pane
                    anchors.fill: parent
                    anchors.margins: SystemMonitorStyle.material ? SettingsMetrics.panePadding : (SystemMonitorStyle.tahoe ? 20 : SystemMonitorStyle.outerPad)
                    key: root.activeKey
                }
            }
        }
    }
}

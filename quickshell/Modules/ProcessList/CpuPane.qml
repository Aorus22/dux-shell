pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import "../../Services/SysmonDevices.js" as Devices
import "../../Common/Format.js" as Format

DevicePane {
    id: root

    readonly property var info: DgopService.cpuInfo
    readonly property var cache: info?.cache ?? null
    readonly property var freqs: info?.coreFrequencies ?? []
    // MHz; offline CPUs report 0
    readonly property real meanMHz: {
        const online = freqs.filter(f => f > 0);
        return online.length > 0 ? online.reduce((a, b) => a + b, 0) / online.length : 0;
    }
    readonly property real clockMHz: meanMHz > 0 ? meanMHz : DgopService.cpuFrequency
    readonly property int threads: info?.count ?? 0
    property var threadHistory: []
    readonly property bool perThread: ProcessListMetrics.cpuPerThread && DgopService.perCoreCpuUsage.length > 0

    function ghz(mhz) {
        return mhz > 0 ? (mhz / 1000).toFixed(2) + " GHz" : null;
    }

    function size(bytes) {
        return bytes > 0 ? Format.formatBytes(bytes, true) : null;
    }

    function count(n) {
        return n > 0 ? n.toLocaleString(Qt.locale(), "f", 0) : null;
    }

    loaded: info !== null
    title: I18n.tr("CPU", "processor label in system monitor")
    subtitle: DgopService.cpuModel
    subtitle2: info?.physicalCores > 0 && threads > 0 ? I18n.tr("%1 cores, %2 threads", "CPU core and thread count").arg(info.physicalCores).arg(threads) : ""
    showChart: !perThread
    chartLabel: I18n.tr("Usage", "chart legend: CPU or GPU utilization")
    chartValue: DgopService.cpuSampleCount === 0 ? "—" : DgopService.cpuUsage.toFixed(0) + "%"
    maximum: 100
    maximumText: "100%"

    headerActions: Item {
        visible: DgopService.perCoreCpuUsage.length > 0
        implicitWidth: SystemMonitorStyle.tahoe ? tahoeModePill.implicitWidth : materialModeGroup.implicitWidth
        implicitHeight: SystemMonitorStyle.tahoe ? tahoeModePill.implicitHeight : materialModeGroup.implicitHeight

        DButtonGroup {
            id: materialModeGroup
            visible: !SystemMonitorStyle.tahoe
            size: "small"
            checkEnabled: false
            model: [I18n.tr("Overall", "CPU chart: usage of all threads together"), I18n.tr("Per thread", "CPU chart mode: one graph per thread")]
            currentIndex: ProcessListMetrics.cpuPerThread ? 1 : 0
            onSelectionChanged: (index, selected) => {
                if (selected)
                    ProcessListMetrics.cpuPerThread = index === 1;
            }
        }

        Rectangle {
            id: tahoeModePill
            visible: SystemMonitorStyle.tahoe
            implicitHeight: SystemMonitorStyle.filterHeight
            implicitWidth: tahoeModeRow.implicitWidth + 4
            radius: height / 2
            color: Theme.withAlpha(Theme.macGlassTextColor, SystemMonitorStyle.isLight ? 0.05 : 0.06)
            border.width: 1
            border.color: Theme.withAlpha(Theme.macGlassTextColor, SystemMonitorStyle.isLight ? 0.09 : 0.10)

            Row {
                id: tahoeModeRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [I18n.tr("Overall", "CPU chart: usage of all threads together"), I18n.tr("Per thread", "CPU chart mode: one graph per thread")]

                    Rectangle {
                        id: modeSeg
                        required property string modelData
                        required property int index
                        readonly property bool selected: (ProcessListMetrics.cpuPerThread ? 1 : 0) === index

                        height: tahoeModePill.height - 4
                        width: Math.max(62, modeLabel.implicitWidth + 18)
                        radius: height / 2
                        color: modeSeg.selected ? Theme.macGlassControlFillStrong : (modeMouse.containsMouse ? SystemMonitorStyle.controlHoverFill : "transparent")
                        border.width: modeSeg.selected ? 1 : 0
                        border.color: Theme.withAlpha(Theme.macGlassTextColor, SystemMonitorStyle.isLight ? 0.10 : 0.12)

                        Behavior on color {
                            ColorAnimation { duration: 100 }
                        }

                        StyledText {
                            id: modeLabel
                            anchors.centerIn: parent
                            text: modeSeg.modelData
                            font.family: SystemMonitorStyle.dataFontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: modeSeg.selected ? Font.DemiBold : Font.Normal
                            color: modeSeg.selected ? SystemMonitorStyle.textPrimary : SystemMonitorStyle.textSecondary
                        }

                        MouseArea {
                            id: modeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ProcessListMetrics.cpuPerThread = modeSeg.index === 1
                        }
                    }
                }
            }
        }
    }

    leftStats: [
        {
            label: I18n.tr("Clock"),
            value: root.ghz(root.clockMHz),
            tooltip: info?.governor ? I18n.tr("Governor", "CPU frequency scaling governor") + ": " + info.governor : ""
        },
        {
            label: I18n.tr("Max clock", "highest clock speed of a CPU or GPU"),
            value: root.ghz(info?.maxFrequency ?? 0)
        },
        {
            label: I18n.tr("Temperature"),
            value: DgopService.cpuTemperature > 0 ? Devices.formatTemp(DgopService.cpuTemperature) : null
        },
        {
            advanced: true,
            label: I18n.tr("Base clock", "CPU nominal frequency"),
            value: root.ghz(info?.baseFrequency ?? 0)
        },
        {
            advanced: true,
            label: I18n.tr("Virtualization", "CPU hardware virtualization, e.g. AMD-V"),
            value: info?.virtualization || null
        },
        {
            advanced: true,
            label: I18n.tr("L3 cache", "CPU cache level"),
            value: root.size(cache?.l3 ?? 0),
            tooltip: [[I18n.tr("L1 cache", "CPU cache level"), root.size((cache?.l1d ?? 0) + (cache?.l1i ?? 0))], [I18n.tr("L2 cache", "CPU cache level"), root.size(cache?.l2 ?? 0)]].filter(p => p[1] !== null).map(p => p[0] + ": " + p[1]).join("\n")
        }
    ]

    rightStats: [
        {
            label: I18n.tr("Processes"),
            value: root.count(DgopService.processCount)
        },
        {
            label: I18n.tr("Threads", "number of threads, CPU or process"),
            value: root.count(DgopService.threadCount)
        },
        {
            label: I18n.tr("Uptime"),
            value: DgopService.uptime ? DgopService.uptime.slice(3) : null
        },
        {
            advanced: true,
            label: I18n.tr("Load Average", "system info label"),
            value: DgopService.loadAverage || null
        },
        {
            advanced: true,
            label: I18n.tr("Open files", "system-wide open file handles"),
            value: root.count(DgopService.openFileCount ?? 0)
        },
        {
            advanced: true,
            label: I18n.tr("Sockets", "CPU sockets on the motherboard"),
            value: root.count(info?.sockets ?? 0)
        }
    ]

    Rectangle {
        visible: root.perThread
        width: parent.width
        height: Math.max(root.chartCardHeight, threadGrid.implicitHeight + Theme.spacingL * 2)
        radius: SystemMonitorStyle.cardRadius
        color: SystemMonitorStyle.cardBg
        border.width: SystemMonitorStyle.borderWidth
        border.color: SystemMonitorStyle.borderColor

        Grid {
            id: threadGrid

            readonly property int rows: Math.max(1, Math.ceil(DgopService.perCoreCpuUsage.length / columns))
            readonly property real cellWidth: (width - spacing * (columns - 1)) / columns
            // Fills the overall chart's height so the stats below stay put; many rows get a floor instead.
            readonly property real cellHeight: Math.max(Theme.listItemHeight, (root.chartCardHeight - Theme.spacingL * 2 - spacing * (rows - 1)) / rows)

            x: Theme.spacingL
            y: Theme.spacingL
            width: parent.width - Theme.spacingL * 2
            columns: Math.max(1, Math.min(8, DgopService.perCoreCpuUsage.length))
            spacing: Theme.spacingS

            Repeater {
                model: root.perThread ? DgopService.perCoreCpuUsage.length : 0

                Rectangle {
                    id: thread

                    required property int index
                    readonly property real usage: DgopService.perCoreCpuUsage[index] ?? 0
                    readonly property real mhz: root.freqs[index] ?? 0

                    width: threadGrid.cellWidth
                    height: threadGrid.cellHeight
                    radius: SystemMonitorStyle.paper ? 0 : (SystemMonitorStyle.adwaita ? 8 : (SystemMonitorStyle.tahoe ? 8 : Theme.cornerRadiusS))
                    color: SystemMonitorStyle.cardAltBg
                    border.width: SystemMonitorStyle.material ? 0 : 1
                    border.color: SystemMonitorStyle.borderColor
                    clip: true

                    MetricChart {
                        anchors.fill: parent
                        anchors.topMargin: threadLabel.height
                        compact: true
                        values: root.threadHistory[thread.index] ?? []
                        maximum: 100
                        historyLength: DgopService.historySize
                    }

                    StyledText {
                        id: threadLabel
                        x: Theme.spacingS
                        topPadding: Theme.spacingXS
                        text: String(thread.index)
                        font.family: SystemMonitorStyle.dataFontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: SystemMonitorStyle.textSecondary
                    }

                    NumericText {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        topPadding: Theme.spacingXS
                        text: Math.round(thread.usage) + "%"
                        font.family: SystemMonitorStyle.dataFontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: SystemMonitorStyle.textPrimary
                    }

                    MouseArea {
                        id: threadHover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    DTooltipHost {
                        text: thread.mhz > 0 ? root.ghz(thread.mhz) : ""
                        target: thread
                        hoverArea: threadHover
                    }
                }
            }
        }
    }
}

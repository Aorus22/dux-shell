import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Modules.Settings.Widgets
import "../../Services/SysmonDevices.js" as Devices
import "../../Common/Format.js" as Format
import "Drives.js" as Drives

Item {
    id: root

    readonly property bool isFloatingWindowSurface: true

    property string currentKey: "cpu"
    property bool showHidden: false

    function scrollToTop() {
        if (pane.item)
            pane.item.contentY = 0;
    }

    readonly property var netKindOrder: ["ethernet", "wifi", "vpn", "other", "virtual", "loopback"]
    readonly property var netKindNames: ({
            ethernet: I18n.tr("Ethernet"),
            wifi: I18n.tr("Wi-Fi"),
            vpn: I18n.tr("VPN")
        })

    function history(key) {
        return DgopService.deviceHistory[key] ?? ({});
    }

    // Bar widgets keep cpu/memory history while this page is closed; use it so the chart starts full.
    function longer(a, b) {
        return (a ?? []).length >= (b ?? []).length ? (a ?? []) : b;
    }

    function rate(value) {
        return value === null || value === undefined ? "—" : Format.formatRate(value, 1);
    }

    function pairTotal(a, b) {
        return a === null || a === undefined || b === null || b === undefined ? "—" : Format.formatRate(a + b, 1);
    }

    readonly property var nets: {
        const kindRank = kind => {
            const i = netKindOrder.indexOf(kind);
            return i < 0 ? netKindOrder.length : i;
        };
        return (DgopService.netRates ?? []).map(n => ({
                    net: n,
                    kind: Devices.interfaceKind(n.iface, n.linkType)
                })).sort((a, b) => kindRank(a.kind) - kindRank(b.kind) || Devices.naturalCompare(a.net.iface, b.net.iface));
    }
    readonly property int hiddenCount: nets.filter(n => Devices.isHiddenByDefault(n.kind)).length

    readonly property var railModel: {
        const processor = I18n.tr("Processor", "system monitor device group: CPU and memory");
        const items = [
            {
                key: "cpu",
                group: processor,
                icon: "memory",
                name: I18n.tr("CPU", "processor label in system monitor"),
                value: DgopService.cpuSampleCount === 0 ? "—" : DgopService.cpuUsage.toFixed(0) + "%",
                values: longer(history("cpu").a, DgopService.cpuHistory),
                maximum: 100
            },
            {
                key: "memory",
                group: processor,
                icon: "developer_board",
                name: I18n.tr("Memory", "system RAM label in system monitor"),
                value: DgopService.memoryInfo === null ? "—" : Format.formatBytes(DgopService.usedMemoryKB * 1024, true) + " / " + Format.formatBytes(DgopService.totalMemoryKB * 1024, true),
                values: longer(history("memory").a, DgopService.memoryHistory),
                maximum: 100
            }
        ];

        for (const g of DgopService.availableGpus ?? []) {
            const key = Devices.deviceKey("gpu", Devices.gpuSlot(g));
            const suspended = g.state === "suspended";
            const off = !Devices.gpuMonitored(DgopService.gpuPciIds, g.pciId, g.busId);
            items.push({
                key: key,
                group: I18n.tr("Graphics"),
                icon: "gpu",
                name: g.fullName,
                value: off ? I18n.tr("Monitoring off", "GPU monitoring is turned off in settings") : suspended ? I18n.tr("Idle", "adjective, printer state", true) : (g.usage != null ? Math.round(g.usage) + "%" : "—"),
                values: suspended || off ? [] : (history(key).a ?? []),
                maximum: 100
            });
        }

        const drives = DriveService.drives ?? [];
        const driveRank = name => {
            const i = drives.indexOf(Drives.driveFor(name, drives));
            return i < 0 ? drives.length : i;
        };
        const disks = (DgopService.diskRates ?? []).filter(d => Devices.isWholeDisk(d.device)).slice().sort((a, b) => driveRank(a.device) - driveRank(b.device) || Devices.naturalCompare(a.device, b.device));
        for (const d of disks) {
            const key = Devices.deviceKey("disk", d.device);
            items.push({
                key: key,
                group: I18n.tr("Storage", "system monitor device group: disks"),
                icon: Drives.driveIcon(Drives.driveFor(d.device, DriveService.drives)),
                name: Drives.driveFor(d.device, DriveService.drives)?.model || d.device,
                value: pairTotal(d.readRate, d.writeRate),
                valueTooltip: I18n.tr("Disk read", "disk read rate") + ": " + rate(d.readRate) + "\n" + I18n.tr("Disk write", "disk write rate") + ": " + rate(d.writeRate),
                values: history(key).a ?? [],
                secondaryValues: history(key).b ?? []
            });
        }

        const shown = nets.filter(n => root.showHidden || !Devices.isHiddenByDefault(n.kind));
        for (const {
            net,
            kind
        } of shown) {
            const key = Devices.deviceKey("net", net.iface);
            const sameKind = shown.filter(n => n.kind === kind).length;
            items.push({
                key: key,
                group: I18n.tr("Network"),
                hidden: Devices.isHiddenByDefault(kind),
                icon: kind === "wifi" ? "wifi" : kind === "vpn" ? "vpn_key" : "lan",
                name: sameKind === 1 && netKindNames[kind] ? netKindNames[kind] : net.iface,
                value: pairTotal(net.rxRate, net.txRate),
                valueTooltip: I18n.tr("Down", "network direction") + ": " + rate(net.rxRate) + "\n" + I18n.tr("Up", "network direction") + ": " + rate(net.txRate),
                values: history(key).a ?? [],
                secondaryValues: history(key).b ?? []
            });
        }
        return items;
    }

    // Per-thread usage history for the CPU pane; it fills while the window is open, whichever page is shown.
    property var threadHistory: []

    Connections {
        target: DgopService
        function onPerCoreCpuUsageChanged() {
            const usage = DgopService.perCoreCpuUsage;
            root.threadHistory = usage.map((u, i) => Format.addToHistory(root.threadHistory[i] || [], u, DgopService.historySize));
        }
    }

    readonly property var activeEntry: railModel.find(e => e.key === currentKey) ?? railModel[0]
    readonly property string activeKey: activeEntry.key
    onActiveKeyChanged: scrollToTop()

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
                    onShowHiddenToggled: root.showHidden = !root.showHidden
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

                Loader {
                    id: pane
                    anchors.fill: parent
                    anchors.margins: SystemMonitorStyle.material ? SettingsMetrics.panePadding : (SystemMonitorStyle.tahoe ? 20 : SystemMonitorStyle.outerPad)
                    sourceComponent: {
                        const prefix = root.activeKey.split(":")[0];
                        return prefix === "disk" ? diskPane : prefix === "net" ? netPane : prefix === "memory" ? memoryPane : prefix === "gpu" ? gpuPane : cpuPane;
                    }
                }
            }
        }
    }

    Component {
        id: cpuPane
        CpuPane {
            values: root.railModel[0].values
            threadHistory: root.threadHistory
        }
    }

    Component {
        id: memoryPane
        MemoryPane {
            values: root.railModel[1].values
        }
    }

    Component {
        id: diskPane
        DiskPane {
            deviceName: root.activeKey.slice(root.activeKey.indexOf(":") + 1)
        }
    }

    Component {
        id: gpuPane
        GpuPane {
            slot: root.activeKey.slice(root.activeKey.indexOf(":") + 1)
        }
    }

    Component {
        id: netPane
        NetworkPane {
            deviceName: root.activeKey.slice(root.activeKey.indexOf(":") + 1)
            title: root.activeEntry.name
        }
    }
}

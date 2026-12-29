import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.Modules.DDash
import qs.Modules.Sysmon
import "../../../Services/SysmonCatalog.js" as SysmonCatalog

Card {
    id: root

    property bool live: Window.window?.visible ?? false

    readonly property var config: Object.assign(SysmonCatalog.normalizeConfig(DashRegistry.cardConfig(entryId, instanceId), SysmonCatalog.defaultDashConfig()), {
        "background": "card",
        "showTopProcesses": false
    })
    // A single tile is the card itself, without padding or a surface of its own.
    readonly property bool soloTile: config.layout === "tiles" && config.metrics.filter(m => m.on).length === 1

    entryId: "sysmon"
    tone: typeof config.tone === "string" ? config.tone : ""
    clipContent: true
    pad: soloTile ? 0 : Theme.spacingM

    MonitorContent {
        anchors.fill: parent
        config: root.config
        active: root.live
        accentColor: DesignSystem.tahoe ? (DesignSystem.tahoeSemantic ? "#0a84ff" : DesignSystem.accentColor) : root.accentColor
        contentColor: DesignSystem.tahoe ? DesignSystem.textColor : root.contentColor
        mutedColor: DesignSystem.tahoe ? DesignSystem.textMuted : root.mutedColor
        tileColor: root.soloTile ? "transparent" : (DesignSystem.material ? root.chipColor : DashMetrics.chipColor)
        trendSecondaryColor: root.tinted || DesignSystem.tahoe ? mutedColor : Theme.tertiary
        tileRadius: {
            if (root.soloTile)
                return DashMetrics.cardRadius;
            if (DesignSystem.material)
                return Theme.cornerRadiusS;
            return DesignSystem.tahoe ? 12 : DesignSystem.controlRadius;
        }
    }
}

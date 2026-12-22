pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.DCommon.Design
import qs.DCommon.Widgets

Item {
    id: root

    required property var frame
    property bool holdLayout: false

    readonly property string kind: frame?.kind ?? ""
    readonly property bool isRule: kind === "rule"
    readonly property bool isNotebook: kind === "notebookHeader" || kind === "notebookSection" || kind === "notebookFooter"
    readonly property bool isPaperCard: CcMetrics.isPaper && (kind === "notebookHeader" || kind === "notebookSection" || kind === "groupCard" || kind === "capsuleCard" || kind === "deckCard")
    readonly property bool isHeaderRuleOnly: kind === "notebookFooter" || isRule
    readonly property bool hasLabel: (frame?.label ?? "") !== ""
    readonly property color fillColor: {
        if (isHeaderRuleOnly)
            return "transparent";
        if (CcMetrics.isTahoe) {
            if (kind === "capsuleStrip")
                return Theme.macGlassControlFill;
            return CcMetrics.tileInactiveColor;
        }
        if (CcMetrics.isMaterial) {
            if (kind === "footerBar")
                return Theme.foregroundColor(Theme.surfaceContainerHigh);
            return Theme.foregroundColor(Theme.cardSurface);
        }
        if (CcMetrics.isPaper)
            return CcMetrics.tileInactiveColor;
        return DesignSystem.cardBg;
    }
    readonly property color borderColor: {
        if (isHeaderRuleOnly)
            return "transparent";
        if (CcMetrics.isTahoe)
            return CcMetrics.surfaceBorderColor;
        if (CcMetrics.isMaterial)
            return Theme.outlineMedium;
        return CcMetrics.surfaceBorderColor;
    }
    readonly property real borderWidth: isHeaderRuleOnly || isPaperCard ? 0 : CcMetrics.surfaceBorderWidth
    readonly property color dividerColor: isNotebook ? DesignSystem.borderStrong : CcMetrics.rowDividerColor
    readonly property color labelColor: CcMetrics.isPaper ? DesignSystem.textColor : CcMetrics.tileInactiveSubtitle

    x: frame?.x ?? 0
    y: frame?.y ?? 0
    width: frame?.w ?? 0
    height: frame?.h ?? 0
    enabled: false

    Behavior on y {
        enabled: CcMetrics.animationsEnabled && !root.holdLayout
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
        }
    }

    Behavior on height {
        enabled: CcMetrics.animationsEnabled && !root.holdLayout
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    PaperCutout {
        anchors.fill: parent
        visible: root.isPaperCard
        fillColor: root.fillColor
        outlined: true
        seed: root.frame?.seed ?? 1
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.isPaperCard && !root.isHeaderRuleOnly
        radius: root.frame?.radius ?? CcMetrics.cardRadius
        color: root.fillColor
        border.width: root.borderWidth
        border.color: root.borderColor
    }

    StyledText {
        visible: root.hasLabel
        LayoutMirroring.enabled: I18n.isRtl
        x: CcMetrics.gridGap
        y: (root.frame?.labelY ?? 0) - root.y
        width: Math.max(0, root.width - CcMetrics.gridGap * 2)
        height: root.frame?.labelHeight ?? Theme.fontSizeSmall
        text: (root.frame?.label ?? "").toUpperCase()
        font.pixelSize: Theme.fontSizeSmall
        font.weight: CcMetrics.headerFontWeight
        color: root.labelColor
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignLeft
    }

    Repeater {
        model: root.frame?.dividers?.length ?? 0

        Rectangle {
            required property int index
            readonly property var divider: root.frame?.dividers?.[index] ?? null

            visible: divider !== null
            x: (divider?.x ?? 0) - root.x
            y: (divider?.y ?? 0) - root.y
            width: divider?.orientation === "v" ? Math.max(1, DesignSystem.dividerWidth) : Math.max(0, divider?.w ?? 0)
            height: divider?.orientation === "h" ? Math.max(1, DesignSystem.dividerWidth) : Math.max(0, divider?.h ?? 0)
            color: root.dividerColor
        }
    }
}

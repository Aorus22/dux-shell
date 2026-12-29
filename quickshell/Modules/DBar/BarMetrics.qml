pragma Singleton

import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DCommon
import qs.DCommon.Design

Singleton {
    readonly property real compactPillThickness: Theme.barHeight - Theme.iconSizeMedium
    readonly property real pressedRadius: DesignSystem.material ? Theme.cornerRadiusS : Math.max(2, DesignSystem.controlRadius - 2)
    readonly property real segmentInnerRadius: DesignSystem.material ? Theme.innerRadius("s") : DesignSystem.groupedListInnerRadius
    readonly property real segmentPressedInnerRadius: DesignSystem.material ? Theme.innerRadius("xs") : Math.max(0, DesignSystem.groupedListInnerRadius - 2)
    readonly property real segmentGap: DesignSystem.material ? Theme.groupedListGap : DesignSystem.groupedListGap
    readonly property real pillGap: Theme.spacingXS
    readonly property real bareGap: Theme.spacingXXS
    readonly property real iconSlot: Theme.iconSizeSmall + Theme.spacingXXS
    readonly property real indicatorDot: Theme.spacingS - Theme.spacingXXS
    readonly property real badgeSize: Theme.spacingS
    readonly property real badgeInset: Theme.spacingXS
    readonly property real pillEntryGap: Theme.spacingS + Theme.spacingXXS
    readonly property real pillRuleLength: Theme.spacingM + Theme.spacingXXS
    readonly property real pillDotSize: Theme.spacingXS - Theme.dividerWidth
    readonly property real mediaControlSize: Theme.iconSizeMedium
    readonly property real menuRowHeight: PopoutMetrics.menuItemHeight
    readonly property real menuPadding: PopoutMetrics.menuPadding
    readonly property real menuItemRadius: PopoutMetrics.menuItemRadius
    readonly property real popoutRowHeight: Math.max((DesignSystem.material ? Theme.listItemHeight : DesignSystem.listItemHeight) + Theme.densityStepM, Theme.buttonHeightS + Theme.spacingXS)
    readonly property real popoutRowTwoLineHeight: (DesignSystem.material ? Theme.listItemTwoLineHeight : DesignSystem.listItemTwoLineHeight) + Theme.densityStepM
    readonly property var elevationLevel: Theme.elevationLevel2
    readonly property real hiddenWidgetOpacity: Theme.onSurface_38.a

    function pillRadius(thickness, style) {
        if (style === "flat")
            return Math.min(DesignSystem.material ? segmentInnerRadius : DesignSystem.controlRadiusFor(thickness, false), thickness / 2);
        if (DesignSystem.paper)
            return Math.min(DesignSystem.controlRadius, thickness / 2);
        if (DesignSystem.adwaita)
            return Math.min(DesignSystem.controlRadius, thickness / 2);
        if (DesignSystem.tahoe)
            return thickness / 2;
        if (thickness < compactPillThickness)
            return Math.min(Theme.cornerRadiusM, thickness / 2);
        return Theme.pillControls ? Theme.fullRadius(thickness, thickness) : Math.min(Theme.cornerRadiusL, thickness / 2);
    }

    function cornerRadius(thickness, style, joined, pressProgress) {
        const resting = joined ? Math.min(segmentInnerRadius, thickness / 2) : pillRadius(thickness, style);
        if (!DesignSystem.shapeMorph)
            return resting;
        const pressed = Math.min(resting, joined || style === "flat" ? segmentPressedInnerRadius : pressedRadius);
        return Math.max(0, resting + (pressed - resting) * Math.max(0, Math.min(1, pressProgress)));
    }

    function widgetStyle(barConfig) {
        return barConfig?.widgetStyle ?? "pills";
    }

    // workspace indicator extents as fractions of the widget thickness: along the bar (compact/active) and across it (slim/activeSlim)
    readonly property var indicatorRatios: ({
            "pills": {
                "compact": 0.7,
                "active": 1.05,
                "slim": 0.5,
                "activeSlim": 0.5
            },
            "dots": {
                "compact": 0.5,
                "active": 0.6,
                "slim": 0.5,
                "activeSlim": 0.6
            },
            "lines": {
                "compact": 0.7,
                "active": 1.6,
                "slim": 0.12,
                "activeSlim": 0.2
            },
            "cards": {
                "compact": 0.75,
                "active": 0.9,
                "slim": 0.5,
                "activeSlim": 0.6
            },
            "expressive": {
                "compact": 0.5,
                "active": 0.7,
                "slim": 0.7,
                "activeSlim": 0.7
            }
        })

    readonly property real indicatorCompactScale: 0.7
    readonly property real indicatorLabelRatio: 0.65
    readonly property real indicatorLabelScale: 1.3
    readonly property real indicatorLabelMin: Math.round(Theme.fontSizeSmall * 0.75)
    readonly property real indicatorDotRatio: 0.18
    readonly property int indicatorDotLimit: 3
    readonly property var indicatorShapes: ["sunny", "arch", "gem", "slanted", "pentagon", "square", "clover4", "diamond"]

    function indicatorShape(slot) {
        return indicatorShapes[Math.max(0, slot) % indicatorShapes.length];
    }

    function indicatorRatio(style, key, compact) {
        return (indicatorRatios[style] ?? indicatorRatios.pills)[key] * (compact ? indicatorCompactScale : 1);
    }

    // roundness 0..100 is the corner as a share of the half thickness; below 0 follows the theme
    function indicatorRadius(style, thickness, roundness) {
        if (roundness >= 0)
            return thickness / 2 * Math.min(100, roundness) / 100;
        if (DesignSystem.paper)
            return Math.min(DesignSystem.badgeRadius, thickness / 2);
        if (DesignSystem.adwaita)
            return Math.min(DesignSystem.controlRadius, thickness / 2);
        if (style === "cards")
            return Math.min(Theme.cornerRadiusXS, thickness / 2);
        return -1;
    }

    // islandBandFit is the inverse of compactFaceThickness; both read these.
    readonly property real islandFaceBloomSmall: 2
    readonly property real islandFaceBloomLarge: 4
    readonly property real islandLargeFaceCompact: 40
    readonly property real islandMinFace: 16
    readonly property real islandMinBandFace: 20

    function gothRadius(barConfig) {
        if (barConfig?.gothCornerRadiusOverride ?? false)
            return Math.max(0, barConfig.gothCornerRadiusValue ?? SettingsData.barConfigDefault("gothCornerRadiusValue"));
        return DesignSystem.material ? Theme.windowRadius : DesignSystem.windowRadius;
    }

    function islandSurface(barConfig) {
        if (SettingsData.islandSetting(barConfig, "islandHighContrast"))
            return Theme.highContrastSurface;
        switch (SettingsData.islandSetting(barConfig, "islandPalette")) {
        case "bright":
            return Theme.surfaceBright;
        case "dim":
            return Theme.surfaceDim;
        }
        return Theme.surfaceRoleColor(barConfig?.surfaceColor, barConfig?.surfaceCustomColor, PopoutMetrics.surfaceBase);
    }

    function widgetFill(barConfig) {
        const transparency = SettingsData.barWidgetTransparency(barConfig);
        if (DesignSystem.paper)
            return "transparent";
        if (Theme.clearGlassSurfaceActive || (DesignSystem.tahoe && SettingsData.widgetBackgroundColor === "default"))
            return Theme.withAlpha(PopoutMetrics.surfaceBase, transparency);
        if (SettingsData.widgetBackgroundColor === "default" && SettingsData.islandPillsFloat(barConfig))
            return Theme.withAlpha(islandSurface(barConfig), transparency);
        // Glass and control fills are overlays. The bar needs a base behind its text.
        return Theme.widgetBackgroundHasAlpha ? Theme.blendAlpha(Theme.widgetBaseBackgroundColor, transparency) : Theme.withAlpha(Theme.widgetBaseBackgroundColor, transparency);
    }

    function compactFaceThickness(compact) {
        return compact + (compact < islandLargeFaceCompact ? islandFaceBloomSmall : islandFaceBloomLarge);
    }

    function islandBandFit(bandThickness, gap) {
        const fittedGap = Math.max(1, Math.min(gap, Math.floor((bandThickness - islandMinBandFace) / 2)));
        const face = Math.max(islandMinFace, Math.round(bandThickness) - fittedGap * 2);
        const large = face - islandFaceBloomLarge;
        return {
            "gap": fittedGap,
            "compact": large >= islandLargeFaceCompact ? large : Math.min(islandLargeFaceCompact - 1, face - islandFaceBloomSmall)
        };
    }
}

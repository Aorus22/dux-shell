pragma Singleton

import QtQuick
import Quickshell
import qs.DCommon.Common as DCommon
import qs.DCommon.Design
import qs.Services

Singleton {
    readonly property real contentPadding: Theme.spacingL + Theme.densityStepS
    readonly property real contentGap: Math.max(Theme.spacingS, Theme.spacingM + Theme.densityStepS)
    readonly property real chromeButtonSize: Theme.iconSizeLarge
    readonly property real chromeIconSize: Theme.iconSizeSmall
    readonly property real panelChromeInset: Theme.spacingS
    readonly property real editOverflow: Math.max(Theme.minimumTouchTargetSize, chromeButtonSize) / 2

    // Shared popup / menu / tooltip chrome driven live by qs.DCommon.Design DesignSystem.
    readonly property bool isAdwaita: DesignSystem.adwaita
    readonly property bool isMaterial: DesignSystem.material
    readonly property bool isTahoe: DesignSystem.tahoe
    readonly property bool isPaper: DesignSystem.paper

    readonly property bool paperShowTape: isPaper && (SettingsData.paperShowTape ?? true)
    readonly property real paperRoughness: SettingsData.paperTearRoughness ?? 5.0
    readonly property real paperGrain: SettingsData.paperGrain ?? 0.04
    readonly property real paperBuffer: isPaper ? 8 : 0

    readonly property bool blurAllowed: !isPaper
    readonly property real clipRadius: isMaterial ? Theme.windowRadius : DesignSystem.popupRadius
    readonly property real surfaceRadius: isPaper ? 0 : clipRadius

    // Paper uses PaperSurface as its visible card, so surfaceColor is transparent on PaperSurface hosts.
    // Share the base before applying each surface's configured opacity.
    readonly property color surfaceBase: {
        if (Theme.clearGlassSurfaceActive)
            return Theme.clearGlassBaseColor;
        if (isPaper)
            return DesignSystem.popupBg;
        return isMaterial ? Theme.hostSurface : Theme.cardSurface;
    }
    readonly property color solidSurfaceColor: Theme.clearGlassSurfaceActive ? Theme.clearGlassSurfaceColor : Theme.withAlpha(surfaceBase, Theme.effectivePopupAlpha)
    readonly property color surfaceColor: isPaper ? "transparent" : solidSurfaceColor
    // Keep blur gated off in Paper mode so a rectangular blur never bleeds past torn edges.
    readonly property color blurSurfaceColor: isPaper ? Theme.withAlpha(DesignSystem.popupBg, 1) : surfaceColor

    readonly property bool _hasUserBlurBorder: (SettingsData.blurBorderEnabled ?? false) && BlurService.borderWidth > 0
    readonly property color _styleBorderColor: {
        if (isMaterial)
            return Theme.layerOutlineWidth > 0 ? Theme.outlineMedium : "transparent";
        if (isTahoe && DesignSystem.tahoeTinted)
            return Theme.macGlassBorderColor;
        return DesignSystem.borderColor;
    }
    readonly property real _styleBorderWidth: isMaterial ? Theme.layerOutlineWidth : DesignSystem.borderWidth

    // Single border source per surface — never stacks BlurService border over DesignSystem border.
    readonly property color solidBorderColor: _hasUserBlurBorder ? BlurService.borderColor : (isPaper ? DesignSystem.borderStrong : _styleBorderColor)
    readonly property real solidBorderWidth: _hasUserBlurBorder ? BlurService.borderWidth : _styleBorderWidth
    readonly property color borderColor: isPaper ? "transparent" : solidBorderColor
    readonly property real borderWidth: isPaper ? 0 : solidBorderWidth

    readonly property bool shadowEnabled: !isPaper && DesignSystem.elevationEnabled && Theme.elevationEnabled && SettingsData.popoutElevationEnabled && Quickshell.env("DMS_DISABLE_LAYER") !== "true" && Quickshell.env("DMS_DISABLE_LAYER") !== "1"
    readonly property bool snowGlassActive: (SettingsData.snowGlassEnabled ?? false) && !isPaper
    readonly property bool enableRipples: DesignSystem.enableRipples && SettingsData.enableRippleEffects
    readonly property real enterScale: isMaterial ? Theme.effectScaleCollapsed : DesignSystem.popupEnterScale

    // Context menu metrics & tokens
    readonly property real menuItemHeight: isMaterial ? DCommon.Style.menuRowHeight : DesignSystem.menuItemHeight
    readonly property real menuDividerHeight: isTahoe ? 7 : DCommon.Style.menuDividerHeight
    readonly property real menuPadding: isAdwaita ? Theme.spacingXS + 2 : Theme.spacingXS
    readonly property real menuItemSpacing: isMaterial ? Theme.groupedListGap : (isTahoe ? 1 : 2)
    readonly property real menuItemRadius: {
        if (isPaper)
            return DesignSystem.controlRadius;
        if (isTahoe)
            return Math.max(DesignSystem.spacingXS, DesignSystem.popupRadius - Theme.spacingS);
        if (isAdwaita)
            return Math.max(DesignSystem.spacingXS, DesignSystem.controlRadius - 1);
        return Theme.cornerRadiusS;
    }
    readonly property int menuFontWeight: DesignSystem.bodyFontWeight
    readonly property int menuSelectedFontWeight: isTahoe ? Font.DemiBold : DesignSystem.bodyFontWeight
    readonly property color menuSeparatorColor: isMaterial ? Theme.outlineHeavy : DesignSystem.dividerColor
    readonly property color menuSelectedFill: {
        if (isMaterial)
            return Theme.tertiaryContainer;
        if (isTahoe)
            return Theme.primary;
        if (isAdwaita)
            return DesignSystem.controlFillHover;
        return DesignSystem.selectedFill;
    }
    readonly property color menuSelectedTextColor: {
        if (isMaterial)
            return Theme.onTertiaryContainer;
        if (isTahoe)
            return Theme.onPrimary;
        return DesignSystem.textColor;
    }
    readonly property color menuHoverFill: isTahoe ? Theme.primary : (isMaterial ? Theme.withAlpha(Theme.onSurface, Theme.stateLayerHover) : DesignSystem.hoverFill)
    readonly property color menuPressedFill: isTahoe ? Theme.withAlpha(Theme.primary, 0.85) : (isMaterial ? Theme.withAlpha(Theme.onSurface, Theme.stateLayerPressed) : DesignSystem.pressedFill)
    readonly property int menuAnimationDuration: isMaterial ? Theme.expressiveDurations.expressiveDefaultSpatial : DesignSystem.animShort
    readonly property int menuFadeDuration: isMaterial ? Theme.expressiveDurations.expressiveFastEffects : DesignSystem.animShort
    readonly property var menuEnterCurve: isMaterial ? Theme.expressiveCurves.expressiveDefaultSpatial : DesignSystem.emphasizedCurve
    readonly property var menuResizeCurve: isMaterial ? Theme.expressiveCurves.expressiveDefaultSpatial : DesignSystem.standardCurve

    // Tooltip metrics & tokens
    readonly property real tooltipRadius: isMaterial ? Theme.cornerRadiusXS : DesignSystem.tooltipRadius
    readonly property real tooltipPaddingH: isTahoe ? Theme.spacingS : Theme.spacingM
    readonly property real tooltipPaddingV: isTahoe ? Theme.spacingXS : Theme.spacingS
    readonly property color tooltipColor: {
        if (isPaper)
            return Theme.withAlpha(DesignSystem.popupBg, Math.max(0.96, Theme.effectivePopupAlpha));
        if (isTahoe)
            return Theme.withAlpha(Theme.clearGlassSurfaceActive ? Theme.clearGlassBaseColor : DesignSystem.popupBg, Math.max(0.90, Theme.effectivePopupAlpha));
        return Theme.tooltipSurface;
    }
    readonly property color tooltipTextColor: (isPaper || isTahoe) ? DesignSystem.textColor : Theme.tooltipText
    readonly property color tooltipBorderColor: isPaper ? DesignSystem.borderStrong : (isMaterial ? "transparent" : DesignSystem.borderColor)
    readonly property real tooltipBorderWidth: isMaterial ? 0 : DesignSystem.borderWidth
}

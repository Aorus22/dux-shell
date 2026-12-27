pragma Singleton

import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Design

Singleton {
    // Delegate style state to the shared DCommon DesignSystem singleton (which reads Theme.designStyle)
    readonly property string designStyle: DesignSystem.style
    readonly property bool isAdwaita: DesignSystem.adwaita
    readonly property bool isMaterial: DesignSystem.material
    readonly property bool isTahoe: DesignSystem.tahoe
    readonly property bool isPaper: DesignSystem.paper

    readonly property bool paperShowTape: isPaper && (SettingsData.paperShowTape ?? true)
    readonly property color paperInk: DesignSystem.textColor
    readonly property color paperInkMuted: DesignSystem.textMuted
    readonly property color paperLine: DesignSystem.dividerColor
    readonly property color paperBorder: DesignSystem.borderStrong

    // Layout dimensions
    readonly property real sidebarWidth: isTahoe ? DesignSystem.sidebarWidth : (isAdwaita ? 248 : (isPaper ? 256 : 336))
    readonly property real compactBreakpoint: 700
    readonly property real contentMaxWidth: isMaterial ? 920 : DesignSystem.clampWidth
    readonly property real paneMaxWidth: contentMaxWidth + panePadding * 2
    readonly property real mediaMaxWidth: 720
    readonly property real windowWidth: 1120
    readonly property real windowHeight: 900
    readonly property real windowMinWidth: 500
    readonly property real windowMinHeight: 400
    readonly property real formDialogWidth: 640
    readonly property real pagePaddingH: isTahoe ? 22 : (isAdwaita ? DesignSystem.spacingXL : (isPaper ? DesignSystem.spacingXL : (Theme.spacingXL + Theme.spacingL)))
    readonly property real basePagePaddingV: isTahoe ? 16 : (isAdwaita ? DesignSystem.spacingL : (isPaper ? DesignSystem.spacingL : (Theme.spacingXL + Theme.spacingS)))
    readonly property real pagePaddingV: basePagePaddingV + Theme.densityStepM
    readonly property real paneMargin: isMaterial ? Theme.windowInset : 0
    readonly property real panePadding: isTahoe ? 16 : (isAdwaita ? 20 : (isPaper ? 22 : Theme.spacingXL))
    readonly property real focusGutter: Theme.focusRingOffset + Theme.focusRingWidth

    // Shape tokens (delegated to DesignSystem)
    readonly property real windowRadius: DesignSystem.windowRadius
    readonly property real paneRadius: isMaterial ? Theme.cornerRadiusL : 0
    readonly property real cardOuterRadius: isMaterial ? Theme.groupedListOuterRadius : DesignSystem.groupedListOuterRadius
    readonly property real controlRadius: DesignSystem.controlRadius
    readonly property real searchRadius: DesignSystem.searchRadius
    readonly property real dialogRadius: DesignSystem.dialogRadius
    readonly property real sidebarInset: DesignSystem.sidebarFloating ? DesignSystem.sidebarMargin : 0
    readonly property real sidebarRadius: DesignSystem.sidebarRadius
    readonly property real sidebarItemRadius: isMaterial ? Theme.groupedListOuterRadius : DesignSystem.navItemRadius

    // Header tokens (delegated to DesignSystem)
    readonly property real pageHeaderHeight: isMaterial ? (Theme.fontSizeXXLarge + Theme.spacingXL + Theme.spacingM) : DesignSystem.headerHeight
    readonly property real headerTitleSize: isMaterial ? Theme.fontSizeLarge : DesignSystem.fontSizeHeader
    readonly property int headerTitleWeight: isMaterial ? Theme.fontWeightMedium : DesignSystem.headerFontWeight
    readonly property real headerVerticalPadding: isTahoe ? 8 : (isAdwaita ? 10 : (isPaper ? 8 : Theme.windowInset))
    readonly property int headerTitleAlignment: isMaterial ? Text.AlignHCenter : DesignSystem.titleAlignment

    // Row & group tokens
    readonly property real rowPaddingH: isMaterial ? (Theme.spacingL + Theme.spacingXS + Theme.densityStepS) : (isPaper ? 16 : 14)
    readonly property real rowPaddingV: isMaterial ? (Theme.spacingL + Theme.densityStepS) : (isTahoe ? 8 : 10)
    readonly property real rowMinHeight: isMaterial ? Math.max(Theme.listItemHeight + Theme.densityStepM, Theme.buttonHeightS + Theme.spacingXS) : DesignSystem.listItemHeight
    readonly property real rowMinHeightTwoLine: isMaterial ? (Theme.listItemTwoLineHeight + Theme.densityStepM) : DesignSystem.listItemTwoLineHeight
    readonly property real cardGap: isMaterial ? (Theme.spacingL + Theme.densityStepS) : (isTahoe ? 16 : (isAdwaita ? 20 : 18))
    readonly property real rowContentSpacing: Theme.spacingL
    readonly property real heroPadding: rowPaddingV
    readonly property real heroLeadingSize: Theme.avatarSize
    readonly property real sectionLabelTopGap: isAdwaita ? 4 : Math.max(Theme.spacingXS, Theme.spacingS + Theme.densityStepS)
    readonly property real sectionLabelBottomGap: isMaterial ? Theme.spacingM : (isTahoe ? 6 : 8)
    readonly property real sectionLabelLeftMargin: isTahoe ? 14 : (isMaterial ? Theme.spacingS : 2)
    readonly property real sectionLabelSize: isTahoe ? 13 : (isAdwaita ? 15 : (isPaper ? 12 : Theme.fontSizeMedium))
    readonly property int sectionLabelWeight: isMaterial ? Theme.fontWeightMedium : Font.Bold
    readonly property color sectionLabelColor: isTahoe ? Theme.macGlassTextColor : (isAdwaita ? DesignSystem.textColor : (isPaper ? DesignSystem.textMuted : Theme.primary))
    readonly property bool sectionLabelUppercase: isPaper

    readonly property real navIconSize: isTahoe ? 22 : (isAdwaita ? 18 : (isPaper ? 20 : Theme.avatarSize))
    readonly property bool navIconBadges: isMaterial && !Theme.classicStyle
    readonly property bool continuousGroups: isMaterial ? Theme.classicStyle : DesignSystem.groupedListDivider
    readonly property real groupGap: isMaterial ? (Theme.classicStyle ? 0 : Theme.groupedListGap) : DesignSystem.groupedListGap
    readonly property real groupInnerRadius: isMaterial ? (Theme.classicStyle ? 0 : Theme.groupedListInnerRadius) : DesignSystem.groupedListInnerRadius
    readonly property real groupEdgeWidth: continuousGroups ? 0 : Theme.layerOutlineWidth
    readonly property real groupFrameWidth: continuousGroups ? (isMaterial ? Theme.layerOutlineWidth : DesignSystem.borderWidth) : 0
    readonly property color groupDividerColor: isMaterial ? Theme.withAlpha(Theme.outline, SettingsData.sectionDividerOpacity) : (isTahoe ? Theme.macGlassBorderColor : DesignSystem.dividerColor)
    readonly property real groupDividerInsetLeft: isTahoe ? 14 : (isPaper ? 14 : (isAdwaita ? 0 : rowPaddingH))
    readonly property real groupDividerInsetRight: isTahoe ? 14 : (isPaper ? 14 : (isAdwaita ? 0 : rowPaddingH))
    readonly property real navItemMinHeight: isMaterial ? rowMinHeight : DesignSystem.navItemHeight
    readonly property real sidebarGroupGap: isTahoe ? 10 : (isMaterial ? Theme.spacingS : 12)
    readonly property real sidebarItemSpacing: isMaterial ? groupGap : 2
    readonly property real searchBarGap: isTahoe ? 10 : (isAdwaita ? 8 : (isPaper ? 10 : Theme.spacingM))

    // Surface & control colors (delegated to DesignSystem so DMS dark/light palettes stay cohesive)
    readonly property color windowBg: isMaterial ? Theme.floatingWindowSurface : DesignSystem.windowBg
    readonly property color sidebarBg: isMaterial ? "transparent" : DesignSystem.sidebarBg
    readonly property color paneColor: isMaterial ? Theme.floatingWindowNestedSurface : (isTahoe ? "transparent" : DesignSystem.windowBg)
    readonly property color sidebarRowColor: isMaterial ? Theme.floatingWindowNestedSurface : "transparent"
    readonly property color rowColor: isMaterial ? Theme.foregroundColor(Theme.chipSurface, true) : (isTahoe ? Theme.macGlassControlFill : DesignSystem.cardBg)
    readonly property color rowBorderColor: isMaterial ? Theme.outlineMedium : (isTahoe ? Theme.macGlassBorderColor : (isPaper ? DesignSystem.borderStrong : DesignSystem.borderColor))
    readonly property color controlSurface: isMaterial ? Theme.chipSurfaceNested : (isTahoe ? Theme.macGlassControlFill : DesignSystem.controlFill)
    readonly property color controlColor: isMaterial ? Theme.foregroundColor(controlSurface, true) : controlSurface
    readonly property color dialogSurface: isMaterial ? Theme.hostSurface : (isTahoe ? Theme.macGlassContentPaneColor : DesignSystem.popupBg)
    readonly property color contentTextColor: isTahoe ? Theme.macGlassTextColor : DesignSystem.textColor
    readonly property color mutedTextColor: isMaterial ? Theme.surfaceVariantText : DesignSystem.textMuted
    readonly property color rowHighlightColor: Theme.withAlpha(Theme.primary, highlightBlend)
    readonly property color selectedRowColor: isTahoe ? Theme.primary : DesignSystem.selectedFill
    readonly property color selectedContentColor: isTahoe ? Theme.onPrimary : ((isAdwaita || isPaper) ? DesignSystem.textColor : Theme.onSelectedContainer)

    // Misc constants (unchanged)
    readonly property real avatarSize: 64
    readonly property real splitDividerHeight: Theme.iconSize
    readonly property real buttonGroupCompactThreshold: 200
    readonly property real inlineSliderMaxWidth: 300
    readonly property real inlineSliderRatio: 0.42
    readonly property real inlineValueWidth: 52
    readonly property real inlineFieldMaxWidth: 360
    readonly property real inlineFieldRatio: 0.5
    readonly property real choiceCardPreviewRatio: 10 / 16
    readonly property real positionPickerMaxWidth: 360
    readonly property real wallpaperThumbRatio: 10 / 16
    readonly property int wallpaperThumbCache: 1024
    readonly property real wallpaperHeroStackWidth: 520
    readonly property real wallpaperHeroSplit: 0.5
    readonly property real disabledOpacity: 0.38
    readonly property real highlightBlend: 0.2
    readonly property real bannerTextMinWidth: 100
    readonly property real fontMenuExtraWidth: 100
    readonly property real swatchTileMinWidth: 96
    readonly property real previewTileMinWidth: 140
    readonly property real emptyStateHeight: 100
    readonly property real noteMaxHeight: 160
    readonly property int transitionDuration: isMaterial ? Theme.expressiveDurations.expressiveFastSpatial : DesignSystem.animPage
    readonly property int fadeDuration: isMaterial ? Theme.expressiveDurations.expressiveEffects : DesignSystem.animShort
    readonly property int exitDuration: isMaterial ? Theme.expressiveDurations.expressiveFastEffects : Math.round(DesignSystem.animShort * 0.75)
    readonly property int pageSettleFrames: 2
    readonly property int pageSettleDeadline: 250
    readonly property int pageSpinnerDelay: 500
}

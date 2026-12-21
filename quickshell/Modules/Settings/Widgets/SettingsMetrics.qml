pragma Singleton

import QtQuick
import Quickshell
import qs.Common

Singleton {
    readonly property real sidebarWidth: Theme.macTahoeActive ? 232 : 336
    readonly property real compactBreakpoint: 700
    readonly property real contentMaxWidth: 920
    readonly property real paneMaxWidth: contentMaxWidth + panePadding * 2
    readonly property real mediaMaxWidth: 720
    readonly property real windowWidth: 1100
    readonly property real windowHeight: 940
    readonly property real windowMinWidth: 500
    readonly property real windowMinHeight: 400
    readonly property real formDialogWidth: 640
    readonly property real pagePaddingH: Theme.macTahoeActive ? 22 : (Theme.spacingXL + Theme.spacingL)
    // Comfortable page padding, for sizes that must not follow density
    readonly property real basePagePaddingV: Theme.macTahoeActive ? 16 : (Theme.spacingXL + Theme.spacingS)
    readonly property real pagePaddingV: basePagePaddingV + Theme.densityStepM
    readonly property real paneMargin: Theme.macTahoeActive ? 0 : Theme.windowInset
    readonly property real panePadding: Theme.macTahoeActive ? 14 : Theme.spacingXL
    // Scroll containers clip at their bounds, so pages grow by this and inset their content to let focus rings bleed
    readonly property real focusGutter: Theme.focusRingOffset + Theme.focusRingWidth
    // [patch lokal] macos tahoe ui mode
    readonly property real paneRadius: Theme.macTahoeActive ? 0 : Theme.cornerRadiusL
    readonly property real pageHeaderHeight: Theme.macTahoeActive ? 42 : (Theme.fontSizeXXLarge + Theme.spacingXL + Theme.spacingM)
    readonly property real rowPaddingH: Theme.macTahoeActive ? 14 : (Theme.spacingL + Theme.spacingXS + Theme.densityStepS)
    readonly property real rowPaddingV: Theme.macTahoeActive ? 8 : (Theme.spacingL + Theme.densityStepS)
    readonly property real rowMinHeight: Theme.macTahoeActive ? 38 : Math.max(Theme.listItemHeight + Theme.densityStepM, Theme.buttonHeightS + Theme.spacingXS)
    readonly property real rowMinHeightTwoLine: Theme.macTahoeActive ? 48 : (Theme.listItemTwoLineHeight + Theme.densityStepM)
    readonly property real cardGap: Theme.macTahoeActive ? 12 : (Theme.spacingL + Theme.densityStepS)
    readonly property real rowContentSpacing: Theme.spacingL
    readonly property real heroPadding: rowPaddingV
    readonly property real heroLeadingSize: Theme.avatarSize
    readonly property real sectionLabelTopGap: Math.max(Theme.spacingXS, Theme.spacingS + Theme.densityStepS)
    readonly property real sectionLabelBottomGap: Theme.spacingM
    readonly property real navIconSize: Theme.avatarSize
    readonly property bool navIconBadges: !Theme.classicStyle
    readonly property bool continuousGroups: Theme.classicStyle || Theme.macTahoeActive
    readonly property real groupGap: continuousGroups ? 0 : Theme.groupedListGap
    readonly property real groupInnerRadius: continuousGroups ? 0 : Theme.groupedListInnerRadius
    // Rows share one frame in a continuous group so Layer outline never doubles up between them
    readonly property real groupEdgeWidth: continuousGroups ? 0 : Theme.layerOutlineWidth
    readonly property real groupFrameWidth: continuousGroups ? (Theme.macTahoeActive ? 1 : Theme.layerOutlineWidth) : 0
    readonly property color groupDividerColor: Theme.macTahoeActive ? Theme.macGlassBorderColor : Theme.withAlpha(Theme.outline, SettingsData.sectionDividerOpacity)
    readonly property real navItemMinHeight: rowMinHeight
    readonly property real sidebarGroupGap: Theme.spacingS
    readonly property real searchBarGap: Theme.spacingM
    readonly property real avatarSize: 64
    readonly property real splitDividerHeight: Theme.iconSize
    readonly property real buttonGroupCompactThreshold: 200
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
    readonly property color paneColor: Theme.macTahoeActive ? "transparent" : Theme.floatingWindowNestedSurface
    readonly property color sidebarRowColor: Theme.macTahoeActive ? "transparent" : Theme.floatingWindowNestedSurface
    readonly property color rowColor: Theme.macTahoeActive ? Theme.macGlassControlFill : Theme.foregroundColor(Theme.chipSurface, true)
    readonly property color controlSurface: Theme.macTahoeActive ? Theme.macGlassControlFill : Theme.chipSurfaceNested
    readonly property color controlColor: Theme.macTahoeActive ? Theme.macGlassControlFill : Theme.foregroundColor(controlSurface, true)
    readonly property color rowHighlightColor: Theme.withAlpha(Theme.primary, highlightBlend)
    readonly property color selectedRowColor: Theme.selectedContainer
    readonly property int transitionDuration: Theme.expressiveDurations.expressiveFastSpatial
    readonly property int fadeDuration: Theme.expressiveDurations.expressiveEffects
    readonly property int exitDuration: Theme.expressiveDurations.expressiveFastEffects
    readonly property int pageSettleFrames: 2
    readonly property int pageSettleDeadline: 250
    readonly property int pageSpinnerDelay: 500
}

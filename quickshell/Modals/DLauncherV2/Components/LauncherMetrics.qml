pragma Singleton

import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Design

Singleton {
    // Dense floor: the 36px row preview needs the room
    readonly property real rowHeight: Math.max(Theme.listItemHeight + Theme.densityStepM, Theme.buttonHeightS + Theme.spacingXS)
    readonly property real rowPadding: Theme.spacingL + Theme.densityStepS
    readonly property real rowGap: DesignSystem.groupedListGap + Math.max(0, Theme.densityStepXS)
    readonly property real tileSize: Theme.launcherTileSize
    readonly property real tileGap: Theme.spacingXS
    readonly property real tileLabelHeight: Theme.spacingXL
    readonly property real tileLabelBlockHeight: tileLabelMetrics.lineSpacing * 2
    readonly property real tileLabelBaseline: tileLabelMetrics.ascent
    // Room for a wrapped second label line below the centred content
    readonly property real tileContentPad: tileLabelBlockHeight - tileLabelBaseline + Theme.spacingXS
    readonly property real tileImageRatio: Theme.launcherImageRatio
    readonly property real rowCardMinWidth: tileSize * 1.5
    readonly property real rowCardGap: Theme.spacingS
    readonly property real rowCardExpandedSpan: 2.5
    // A free-spinning or high-resolution wheel keeps sending notches; one burst moves one card
    readonly property int rowWheelQuietMs: 150
    readonly property real tileMinHeight: tileGap + gridIconSize + Theme.spacingS + tileLabelBaseline + tileContentPad * 2
    // Grid cells follow the list pitch so every density fits the same whole rows
    readonly property real gridDensityScale: (rowHeight + rowGap) / (Theme.listItemHeight + Theme.groupedListGap)
    readonly property real pillHeight: Theme.fieldHeightLarge
    // Search bar dibuat kecil (komposisi GNOME/COSMIC), tidak full-width
    readonly property real searchHeight: 40
    readonly property real searchWidth: 640
    // GNOME-like fullscreen: konten tidak menempel ke tepi, dan turun di bawah bar
    readonly property real contentMaxWidth: 1200
    readonly property real topInset: 64
    readonly property real sectionHeight: Math.max(Theme.buttonHeightXXS, Theme.buttonHeightXS + Theme.densityStepS)
    readonly property real resultsGap: Theme.spacingXS
    readonly property real sectionBand: sectionHeight + resultsGap
    readonly property real headerButtonSize: Math.min(Theme.buttonHeightXS, sectionHeight)
    readonly property real headerInset: (headerButtonSize - Theme.iconSizeSmall) / 2
    readonly property real iconSize: Theme.avatarSize + Theme.densityStepS
    readonly property real gridIconSize: Theme.iconSizeLarge + Theme.spacingL
    readonly property real iconsIconSize: Theme.iconSizeLarge + Theme.spacingXL + Theme.densityStepS
    readonly property real iconsCellHeight: tileGap + iconsIconSize + Theme.spacingS + tileLabelBaseline + tileContentPad * 2
    readonly property real previewWidth: Theme.listItemHeight
    readonly property real previewHeight: Theme.avatarSize
    readonly property real footerHeight: Math.max(Theme.buttonHeightXXS, Theme.buttonHeightXS + Theme.densityStepS)
    readonly property real chromeHeight: Theme.spacingM + searchHeight + resultsGap
    readonly property real modeChipHeight: Theme.buttonHeightXS - Theme.spacingXS * 2
    readonly property int maxVisibleRows: Theme.launcherMaxVisibleRows
    readonly property real fadeLength: Theme.spacingXL
    readonly property real maxResultsHeight: maxVisibleRows * (rowHeight + rowGap) + sectionBand + fadeLength
    readonly property real minSearchWidth: Theme.fieldDefaultWidth
    readonly property int selectionDuration: Theme.shorterDuration
    readonly property real screenMargin: 0
    readonly property real spotlightWidth: Theme.launcherWidthWide
    readonly property real spotlightTopFraction: 0.33
    readonly property real spotlightInset: Theme.spacingM

    readonly property real folderAnchorGap: Theme.spacingS
    readonly property int folderMaxColumns: 4
    readonly property int folderMaxVisibleRows: 3
    readonly property real popupEnterScale: Theme.popupEnterScale
    // Drag scrolling must work when animation durations are zero.
    readonly property int dragScrollInterval: 50
    readonly property real dragLiftScale: 1.08
    readonly property real dropTargetScale: 1.04
    readonly property real dragSourceOpacity: 0.38
    readonly property real dropTargetOutlineWidth: Theme.outlineWidth * 2

    FontMetrics {
        id: tileLabelMetrics
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Theme.fontWeightMedium
        font.family: Theme.fontFamily
    }

    function sizeWidth(size) {
        switch (size) {
        case "micro":
            return Theme.launcherWidthMicro;
        case "medium":
            return Theme.launcherWidthWide;
        case "large":
            return Theme.launcherWidthLarge;
        case "compact":
            // landscape ala COSMIC
            return 4000;
        default:
            return Theme.launcherWidthDefault;
        }
    }

    function sizeRows(size) {
        switch (size) {
        case "micro":
            return 6;
        case "medium":
            return 10;
        case "large":
            return 13;
        case "compact":
            return 20;
        default:
            return 8;
        }
    }

    function footerShown(size) {
        return size !== "micro" && SettingsData.dankLauncherV2ShowFooter;
    }

    // edgeInset: the painted border lifts the footer, which would otherwise eat into the rows.
    function sizeHeight(size, edgeInset = 0, footer = true) {
        return chromeHeight + (footer ? footerHeight : Theme.spacingM) + edgeInset + sectionBand + sizeRows(size) * (rowHeight + rowGap) + fadeLength;
    }

    function spotlightRadius(width) {
        return DesignSystem.pillControls ? Theme.fullRadius(width, pillHeight) : DesignSystem.searchRadius;
    }

    function spotlightBottomRadius(width, contentHeight) {
        const pill = spotlightRadius(width);
        const target = DesignSystem.material ? Theme.windowRadius : DesignSystem.popupRadius;
        const t = Math.max(0, Math.min(1, (contentHeight - pillHeight) / Math.max(1, target)));
        return pill + (target - pill) * t;
    }

    function spotlightY(screenHeight, insetTop, insetBottom) {
        const usable = Math.max(pillHeight, screenHeight - insetTop - insetBottom);
        const preferred = insetTop + Math.max(0, usable * spotlightTopFraction - pillHeight / 2);
        const maxY = Math.max(insetTop, screenHeight - insetBottom - pillHeight);
        return Math.max(insetTop, Math.min(preferred, maxY));
    }
}

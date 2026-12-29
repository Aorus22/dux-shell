pragma Singleton

import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Settings.Widgets

Singleton {
    id: root

    // Reads Theme.designStyle reactively once available; falls back cleanly to legacy flags.
    readonly property string style: {
        const s = typeof Theme.designStyle === "string" ? Theme.designStyle : "";
        if (s === "adwaita" || s === "material" || s === "tahoe" || s === "paper")
            return s;
        if (typeof SettingsData !== "undefined" && (SettingsData.paperModeEnabled ?? false))
            return "paper";
        if (Theme.macTahoeActive)
            return "tahoe";
        return "material";
    }

    readonly property bool adwaita: style === "adwaita"
    readonly property bool material: style === "material"
    readonly property bool tahoe: style === "tahoe"
    readonly property bool paper: style === "paper"
    readonly property bool isLight: Theme.isLightMode

    // Paper notebook tones matching PaperSurface/DLauncherV2, adapted to light/dark.
    readonly property color paperDesk: isLight ? "#E8DFC8" : "#181C22"
    readonly property color paperSheet: isLight ? "#F6EFE0" : "#1F242B"
    readonly property color paperCard: isLight ? "#FAF5E8" : "#272D35"
    readonly property color paperTabIdle: isLight ? "#E5D8BC" : "#232830"
    readonly property color paperRule: isLight ? "#D7CCB5" : "#343C47"
    readonly property color paperMargin: isLight ? Qt.rgba(0.75, 0.34, 0.30, 0.45) : Qt.rgba(0.72, 0.40, 0.38, 0.42)
    readonly property color paperInk: isLight ? "#2E2A24" : "#E8E3D5"
    readonly property color paperInkDim: isLight ? Qt.rgba(0.18, 0.16, 0.14, 0.65) : Qt.rgba(0.91, 0.89, 0.84, 0.62)
    readonly property color paperInkLine: isLight ? Qt.rgba(0.28, 0.24, 0.19, 0.35) : Qt.rgba(0.84, 0.80, 0.72, 0.28)
    readonly property color paperHighlight: isLight ? Qt.rgba(0.96, 0.86, 0.48, 0.48) : Qt.rgba(0.86, 0.72, 0.34, 0.22)
    readonly property color paperChartInk: isLight ? "#2B4C7E" : "#8AB4F8"
    readonly property color paperChartInk2: isLight ? "#A63D33" : "#E07A6E"

    // Unified surface palette derived from Theme tokens (except Paper's notebook stock).
    readonly property color windowBg: {
        if (paper)
            return paperDesk;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLowest : Theme.surfaceContainerLow;
        if (tahoe)
            return SettingsData.blurEnabled ? (Theme.clearGlassSurfaceActive ? Theme.floatingWindowSurface : Theme.withAlpha(Theme.floatingWindowSurface, SettingsData.glassWindowOpacity ?? 0.80)) : Theme.floatingWindowSurface;
        return SettingsData.blurEnabled ? (Theme.clearGlassSurfaceActive ? Theme.floatingWindowSurface : Theme.withAlpha(Theme.floatingWindowSurface, SettingsData.glassWindowOpacity ?? 0.80)) : Theme.floatingWindowSurface;
    }

    readonly property color sidebarBg: {
        if (paper)
            return paperTabIdle;
        if (adwaita)
            return isLight ? Theme.blend(Theme.surfaceContainerLow, Theme.surfaceText, 0.02) : Theme.surfaceContainerHigh;
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.04 : 0.05);
        return "transparent";
    }

    readonly property color contentBg: {
        if (paper)
            return paperSheet;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLowest : Theme.surfaceContainerLow;
        if (tahoe)
            return "transparent";
        return Theme.surfaceContainerLow;
    }

    readonly property color cardBg: {
        if (paper)
            return paperCard;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLowest : Theme.blend(Theme.surfaceContainerLow, Theme.surfaceText, 0.06);
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.035 : 0.04);
        return SettingsMetrics.rowColor;
    }

    readonly property color cardAltBg: {
        if (paper)
            return paperSheet;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLow : Theme.surfaceContainer;
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.06 : 0.07);
        return Theme.foregroundColor(Theme.chipSurfaceNested, true);
    }

    // Cards inside a drive card, which only Material fills with a tone of its own.
    readonly property color nestedCardBg: material ? cardAltBg : cardBg

    // Track behind a usage bar.
    readonly property color trackColor: {
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.10 : 0.12);
        return material ? Theme.chipSurfaceNested : cardAltBg;
    }

    readonly property color rowZebraBg: {
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.025 : 0.03);
        if (paper)
            return "transparent";
        if (adwaita)
            return "transparent";
        return Theme.surfaceContainer;
    }

    readonly property color headerBg: {
        if (paper)
            return paperCard;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLowest : Theme.surfaceContainerLow;
        if (tahoe)
            return "transparent";
        return cardBg;
    }

    readonly property color toolbarBg: {
        if (paper)
            return paperDesk;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLowest : Theme.surfaceContainerLow;
        if (tahoe)
            return "transparent";
        return "transparent";
    }

    readonly property color controlFill: {
        if (paper)
            return paperCard;
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.07 : 0.10);
        if (tahoe)
            return Theme.macGlassControlFill;
        return Theme.surfaceContainerHigh;
    }

    readonly property color controlFillStrong: {
        if (paper)
            return paperHighlight;
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.11 : 0.14);
        if (tahoe)
            return Theme.macGlassControlFillStrong;
        return Theme.selectedContainer;
    }

    readonly property color controlHoverFill: {
        if (paper)
            return Theme.withAlpha(paperInk, 0.06);
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, 0.06);
        if (tahoe)
            return Theme.macGlassControlFill;
        return Theme.withAlpha(Theme.onSurface, Theme.stateLayerHover);
    }

    readonly property color borderColor: {
        if (paper)
            return paperInkLine;
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.10 : 0.12);
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.09 : 0.10);
        return Theme.outlineMedium;
    }

    readonly property color borderStrong: {
        if (paper)
            return paperInkLine;
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.14 : 0.16);
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.13 : 0.14);
        return Theme.outlineMedium;
    }

    readonly property color dividerColor: {
        if (paper)
            return paperRule;
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.08 : 0.10);
        if (tahoe)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.08 : 0.09);
        return Theme.outlineLight;
    }

    readonly property color textPrimary: paper ? paperInk : Theme.surfaceText
    readonly property color textSecondary: paper ? paperInkDim : Theme.surfaceVariantText
    // Zero and unreadable values step back, so the rows that are doing something stand out.
    readonly property color textIdle: tahoe ? Theme.withAlpha(Theme.surfaceText, isLight ? 0.50 : 0.42) : textSecondary
    readonly property color accent: paper ? paperChartInk : Theme.primary
    readonly property color accentSecondary: paper ? paperChartInk2 : Theme.tertiary
    readonly property color danger: paper ? paperChartInk2 : Theme.error
    readonly property color warning: paper ? (isLight ? "#A16207" : "#E5B454") : Theme.warning
    readonly property color success: paper ? (isLight ? "#2F6F4E" : "#6FB38E") : Theme.success

    readonly property color selectedBg: {
        if (paper)
            return paperHighlight;
        if (adwaita)
            return Theme.withAlpha(Theme.surfaceText, isLight ? 0.10 : 0.13);
        if (tahoe)
            return Theme.macGlassControlFillStrong;
        return Theme.selectedContainer;
    }

    readonly property color selectedText: paper ? paperInk : (adwaita || tahoe ? textPrimary : Theme.onSecondaryContainer)

    readonly property color dialogSurface: {
        if (paper)
            return paperCard;
        if (adwaita)
            return isLight ? Theme.surfaceContainerLowest : Theme.surfaceContainerHigh;
        if (tahoe)
            return isLight ? Qt.rgba(0.97, 0.97, 0.98, 0.94) : Qt.rgba(0.14, 0.14, 0.16, 0.94);
        return Theme.hostSurface;
    }

    // Typography
    readonly property string dataFontFamily: paper ? Theme.monoFontFamily : Theme.fontFamily
    readonly property real rowFontSize: adwaita ? Theme.fontSizeSmall + 1 : (tahoe ? Theme.fontSizeSmall + 1 : Theme.fontSizeMedium)
    readonly property real toolbarControlHeight: Math.max(32, Theme.fontSizeMedium + Theme.spacingL)
    readonly property real filterHeight: tahoe ? toolbarControlHeight - Theme.spacingXS : 32
    readonly property real headerBarHeight: adwaita ? 47 : (tahoe ? toolbarControlHeight + Theme.spacingL : (paper ? 46 : 48))

    // Shape metrics
    readonly property real windowRadius: paper ? 2 : (adwaita ? 15 : (tahoe ? 18 : Theme.windowRadius))
    readonly property real paneRadius: paper ? 2 : (adwaita ? 12 : (tahoe ? 12 : Theme.cornerRadiusL))
    readonly property real cardRadius: paper ? 0 : (adwaita ? 12 : (tahoe ? 10 : Theme.cornerRadiusL))
    readonly property real groupOuterRadius: paper ? 0 : (adwaita ? 12 : (tahoe ? 10 : Theme.groupedListOuterRadius))
    readonly property real groupInnerRadius: paper ? 0 : (adwaita ? 0 : (tahoe ? 0 : Theme.groupedListInnerRadius))
    readonly property real controlRadius: paper ? 2 : (adwaita ? 9 : (tahoe ? 999 : Theme.cornerRadiusM))
    readonly property real chipRadius: paper ? 2 : (adwaita ? 9 : (tahoe ? 999 : Theme.cornerRadiusXL))
    readonly property real dialogRadius: paper ? 2 : (adwaita ? 15 : (tahoe ? 18 : Theme.windowRadius))
    readonly property real rowRadius: paper ? 0 : (adwaita ? 9 : (tahoe ? 6 : Theme.groupedListInnerRadius))

    // Density & layout
    readonly property real rowHeight: adwaita ? 34 : (tahoe ? toolbarControlHeight : (paper ? 34 : Theme.buttonHeightXS + Theme.spacingXS))
    readonly property real processHeaderHeight: adwaita ? 34 : (tahoe ? toolbarControlHeight : (paper ? 34 : Theme.buttonHeightXS + Theme.spacingXS))
    readonly property real statRowHeight: adwaita ? 38 : (tahoe ? 28 : (paper ? 32 : Theme.iconButtonSize))
    // Tahoe table rows are rounded stripes set in from the card edge.
    readonly property real rowInset: tahoe ? Theme.spacingXS : 0
    readonly property real groupGap: (adwaita || tahoe || paper) ? 0 : Theme.groupedListGap
    readonly property real borderWidth: (adwaita || tahoe || paper) ? 1 : Theme.layerOutlineWidth
    readonly property real sidebarWidth: adwaita ? 224 : (tahoe ? 248 : Theme.navigationRailWidth * 3)
    readonly property real outerPad: adwaita ? 18 : (tahoe ? 14 : (paper ? 18 : Theme.spacingL))
    // Tahoe pages sit on a rounded pane set in from the window edge.
    readonly property real pageInset: tahoe ? 10 : 0
    readonly property real groupPadH: adwaita ? 14 : (tahoe ? 14 : (paper ? 14 : Theme.spacingL))
}

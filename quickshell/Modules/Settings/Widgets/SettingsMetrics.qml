pragma Singleton

import QtQuick
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Settings as DSettings

DSettings.SettingsTokens {
    readonly property real compactBreakpoint: 700
    readonly property real splitBreakpoint: sidebarWidth + windowMinWidth
    readonly property real mediaMaxWidth: 720
    readonly property real lockPreviewMaxWidth: 1080
    readonly property real windowWidth: 1100
    readonly property real windowHeight: 940
    readonly property real windowMinWidth: 500
    readonly property real windowMinHeight: 400
    readonly property real formDialogWidth: 640
    readonly property real pagePaddingH: isMaterial ? Theme.spacingXL + Theme.spacingL : (isTahoe ? 22 : DesignSystem.spacingXL)
    readonly property real panePadding: isMaterial ? Theme.spacingXL : (isTahoe ? 16 : (isAdwaita ? 20 : 22))
    readonly property real paneRadius: isMaterial ? Theme.cornerRadiusL : 0
    // Centers the page title on the sidebar search field
    readonly property real pageHeaderHeight: isMaterial ? Theme.fieldHeightLarge + paneMargin * 2 : DesignSystem.headerHeight
    readonly property real pageTitleSize: isMaterial ? Theme.fontSizeXLarge : (isTahoe ? 20 : (isAdwaita ? 24 : 22))
    readonly property int pageTitleWeight: isMaterial ? Theme.fontWeightMedium : Font.Bold
    readonly property real controlRadius: DesignSystem.controlRadius
    readonly property real inlineFieldMaxWidth: 360
    readonly property real inlineFieldRatio: 0.5
    readonly property real sidebarInset: DesignSystem.sidebarFloating ? DesignSystem.sidebarMargin : 0
    readonly property real sidebarRadius: DesignSystem.sidebarRadius
    readonly property real sidebarPaddingH: isMaterial ? paneMargin : (isTahoe ? 14 : 10)
    readonly property real sidebarPaddingBottom: isMaterial ? paneMargin : (isTahoe ? 16 : 12)
    readonly property real sidebarSearchInset: isMaterial ? paneMargin : 12
    readonly property real sidebarSearchTop: isMaterial ? 0 : (isTahoe ? 16 : 10)
    readonly property real heroPadding: rowPaddingV
    readonly property real avatarSize: 64
    readonly property real splitDividerHeight: Theme.iconSize
    readonly property real choiceCardPreviewRatio: 10 / 16
    readonly property real positionPickerMaxWidth: 360
    readonly property real tileMinWidth: 300
    readonly property real tileGap: Theme.spacingS
    readonly property real wallpaperThumbRatio: 10 / 16
    readonly property int wallpaperThumbCache: 1024
    readonly property int wallpaperGridColumns: 5
    readonly property real wallpaperHeroLockShare: 0.3
    readonly property int wallpaperCarouselItems: 5
    readonly property int wallpaperPoolRows: 2
    readonly property real bannerTextMinWidth: 100
    readonly property real fontMenuExtraWidth: 100
    readonly property real swatchTileMinWidth: 96
    readonly property real previewTileMinWidth: 140
    readonly property real emptyStateHeight: 100
    readonly property real noteMaxHeight: 160
    // On light surfaces the rows are the white cards, so the pane stays at the host tone, the sidebar recesses under it and controls step down to chips
    readonly property color sidebarBg: isMaterial ? "transparent" : DesignSystem.sidebarBg
    readonly property color windowBg: isMaterial ? Theme.floatingWindowSurface : DesignSystem.windowBg
    readonly property color dialogSurface: isMaterial ? Theme.hostSurface : (isTahoe ? Theme.macGlassContentPaneColor : DesignSystem.popupBg)
    readonly property color sidebarColor: Theme.lightSurfaces ? Theme.foregroundColor(Theme.hostRecessSurface, true) : "transparent"
    // Pure black keeps the window itself on the black host
    readonly property color paneColor: {
        if (isTahoe)
            return Theme.macTahoeSidebarVibrancy ? Theme.macGlassContentPaneColor : "transparent";
        if (!isMaterial)
            return DesignSystem.windowBg;
        return Theme.lightSurfaces || Theme.pureBlackSurfaces ? "transparent" : Theme.floatingWindowNestedSurface;
    }
    readonly property bool sidebarTwoTone: SettingsData.settingsWindowSidebarTone === "two"
    // One tone runs the pane surface under the sidebar too
    readonly property color windowSidebarColor: isMaterial ? (sidebarTwoTone ? sidebarColor : paneColor) : "transparent"
    readonly property color windowPaneColor: paneColor
    readonly property int transitionDuration: isMaterial ? Theme.expressiveDurations.expressiveFastSpatial : DesignSystem.animPage
    // M3 transitions stay on the legacy emphasized easing: MaterialFadeThrough and MaterialSharedAxis in material-components-android
    readonly property int pageTransitionDuration: Theme.motionMs(450)
    readonly property var pageTransitionCurve: [0.05, 0, 0.133333, 0.06, 0.166666, 0.4, 0.208333, 0.82, 0.25, 1, 1, 1]
    readonly property real pageFadeThreshold: 0.35
    readonly property real pageEnterScale: 0.92
    readonly property real pageSlideDistance: 30
    readonly property int pageCacheLimit: 6
    // A hub's header cards sit in a loader and a column below the page's own column
    readonly property int deferredCardSearchDepth: 3
    readonly property int pageBuildSlice: 4
    // Cards past the first screen handed to the incubator at once; it still builds them one after another
    readonly property int pageIncubationDepth: 3
    readonly property int pageAnticipationDelay: 90
    readonly property int pageTeardownInterval: 50
    readonly property int pageSpinnerDelay: 500
    readonly property int pageDataWait: 300
    readonly property real fieldWidthXS: Theme.iconButtonSize * 1.5
    readonly property real fieldWidthS: Theme.iconButtonSize * 2
    readonly property real fieldWidthM: Theme.iconButtonSize * 5
    readonly property real fieldWidthL: Theme.iconButtonSize * 8
    readonly property real fieldWidthXL: Theme.iconButtonSize * 10
}

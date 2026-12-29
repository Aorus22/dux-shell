import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.DCommon.Design
import qs.DCommon.Widgets
import "./CcSliderStyle.js" as SliderStyle

Item {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    property var widgetData: ({})
    property var widgetDef: null
    property var host: null
    property bool live: true
    property bool interactive: true
    property real columns: 4
    property real rows: 1
    property bool compact: columns <= 2 && rows === 1
    property bool small: false
    readonly property real bodyInset: small ? Math.max(0, (height - CcMetrics.smallRowHeight) / 2) : 0
    property string iconName: ""
    property string iconLabel: ""
    property string iconTooltip: ""
    property string sliderLabel: ""
    property bool showDetailAction: false
    property string detailLabel: I18n.tr("Details")
    property bool muted: false
    property real referenceValue: -1
    property bool showInlineValue: false
    property alias slider: slider
    property alias minimum: slider.minimum
    property alias maximum: slider.maximum
    property alias valueOverride: slider.valueOverride
    property alias wheelStep: slider.wheelStep
    property bool sliderEnabled: true
    property alias isDragging: slider.isDragging

    readonly property bool isTahoe: CcMetrics.isTahoe
    readonly property bool isAdwaita: CcMetrics.isAdwaita
    readonly property bool isMaterial: CcMetrics.isMaterial
    readonly property bool isPaper: CcMetrics.isPaper
    readonly property bool tall: height >= CcMetrics.gridRowUnit * 2
    readonly property bool expressive: isMaterial && widgetData?.sliderStyle === "expressive"
    readonly property bool vertical: tall && width < height
    readonly property bool useEmbeddedIcon: isTahoe
    readonly property bool useInsetIcon: useEmbeddedIcon || expressive
    readonly property bool showLeadingAction: !useInsetIcon
    readonly property bool showTrailingDetail: isAdwaita && showDetailAction
    readonly property bool showPaperReadout: (SliderStyle.showPaperReadout(isPaper, tall, width, CcMetrics.columnWidth * 3.5) || (showInlineValue && !tall && !useEmbeddedIcon && !showTrailingDetail)) && !vertical
    readonly property bool showLabel: tall && !vertical && width >= CcMetrics.expandedTileMinWidth
    readonly property bool showNumber: tall && (!vertical || height >= CcMetrics.gridRowUnit * 3)
    readonly property real bodyRadius: isMaterial && !tall ? Theme.cornerRadiusM : CcMetrics.cardRadius
    // The outermost handle stays inside the rounded end, like the round action button.
    readonly property real endInset: {
        if (tall)
            return 0;
        const half = (height - bodyInset * 2) / 2;
        const radius = Math.min(small ? CcMetrics.pillRadius(width, half * 2) : bodyRadius, half);
        const over = slider.handleHeight / 2 - (half - radius);
        return (over > 0 ? radius - Math.sqrt(Math.max(0, radius * radius - over * over)) : 0) + Theme.spacingXS;
    }
    readonly property real contentPadding: tall ? (vertical ? Theme.spacingS : CcMetrics.tallTilePadding) : 0
    readonly property real actionSize: {
        const base = isMaterial ? (compact ? CcMetrics.touchTarget : Math.max(CcMetrics.touchTarget, CcMetrics.iconBoxSize)) : tall ? Math.max(CcMetrics.touchTarget, CcMetrics.tileBadgeSize) : CcMetrics.tileBadgeSize;
        const maxW = Math.max(0, width - contentPadding * 2);
        const maxH = tall ? Math.min(CcMetrics.tileHeight, Math.max(0, height - contentPadding * 2 - CcMetrics.touchTarget - (vertical ? Theme.spacingS : Theme.spacingM))) : height;
        return Math.max(0, Math.min(base, maxW, maxH));
    }
    readonly property real detailButtonSize: Math.max(0, Math.min(isAdwaita ? Theme.buttonHeightXS + Theme.spacingXS : actionSize, tall ? actionSize : height))
    readonly property string displayedValueText: slider.formatValue(slider.valueOverride >= 0 ? slider.valueOverride : slider.value)
    readonly property string widestValueText: {
        let widest = "";
        const samples = [slider.minimum, slider.maximum];
        if (slider.valueOverride >= 0)
            samples.push(slider.valueOverride);
        for (let i = 0; i < samples.length; i++) {
            const candidate = slider.formatValue(samples[i]);
            if (candidate.length > widest.length)
                widest = candidate;
        }
        return widest;
    }

    // Contrast-verified colors computed over the actual composited glass/card backdrop.
    readonly property color darkInk: "#1d1d1f"
    readonly property color lightInk: "#f5f5f7"
    readonly property color styleBackdrop: isTahoe ? Theme.macGlassContentPaneColor : DesignSystem.cardBg
    readonly property color tahoeTrackColor: CcMetrics.isLight ? Theme.macGlassControlFill : Theme.macGlassTrackFill
    readonly property color tahoeActiveBase: CcMetrics.isLight ? Theme.primary : Qt.rgba(1, 1, 1, 0.92)
    readonly property color tahoeFillColor: muted ? SliderStyle.mixColors(SliderStyle.compositeColor(tahoeActiveBase, styleBackdrop), SliderStyle.compositeColor(tahoeTrackColor, styleBackdrop), 0.48) : tahoeActiveBase
    readonly property color tahoeThumbColor: Qt.rgba(1, 1, 1, 1)
    readonly property color tahoeThumbBorderColor: CcMetrics.isLight ? Qt.rgba(0, 0, 0, 0.18) : Qt.rgba(0, 0, 0, 0.24)
    readonly property color resolvedFillColor: {
        if (isTahoe)
            return tahoeFillColor;
        if (isPaper)
            return muted ? SliderStyle.mixColors(DesignSystem.accentColor, DesignSystem.controlFill, 0.55) : DesignSystem.accentColor;
        if (isAdwaita)
            return muted ? SliderStyle.mixColors(Theme.primary, DesignSystem.controlFill, 0.48) : Theme.primary;
        return Theme.primary;
    }
    readonly property color resolvedTrackColor: {
        if (isTahoe)
            return tahoeTrackColor;
        if (isMaterial)
            return Theme.secondaryContainer;
        return DesignSystem.controlFill;
    }
    readonly property color resolvedFillTextColor: SliderStyle.contrastOn(resolvedFillColor, styleBackdrop, darkInk, lightInk, 4.5)
    readonly property color resolvedTrackTextColor: SliderStyle.contrastOn(resolvedTrackColor, styleBackdrop, darkInk, lightInk, 4.5)
    readonly property color resolvedThumbTextColor: SliderStyle.contrastOn(tahoeThumbColor, styleBackdrop, darkInk, lightInk, 4.5)
    readonly property real tahoeTrackHeight: SliderStyle.tahoeCapsuleHeight(trackArea.height, trackArea.width, tall, vertical, Theme.buttonHeightXS - Theme.spacingXS, Theme.buttonHeightXS + Theme.spacingXS, Theme.sliderTrackHeightL)
    readonly property real paperTrackExtent: SliderStyle.paperTrackHeight(vertical ? trackArea.width : trackArea.height, 10, tall ? 20 : 16)
    readonly property real paperHandleExtent: SliderStyle.paperHandleHeight(vertical ? trackArea.width : trackArea.height, paperTrackExtent, 20, tall ? 32 : 26)
    readonly property bool isBoosted: maximum > 100 && (valueOverride >= 0 ? valueOverride : slider.value) > 100

    signal iconClicked
    signal expandClicked
    signal sliderValueChanged(int newValue)

    width: parent?.width ?? 0
    height: CcMetrics.sliderRowHeight

    StyledTextMetrics {
        id: readoutMetrics
        text: root.widestValueText
        font.pixelSize: Theme.fontSizeSmall
        font.weight: CcMetrics.controlFontWeight
    }

    PaperCutout {
        anchors.fill: parent
        visible: root.tall && root.isPaper
        fillColor: CcMetrics.tileInactiveColor
        outlined: true
        seed: 23
        z: -1
    }

    Rectangle {
        anchors.fill: parent
        radius: root.bodyRadius
        color: CcMetrics.tileInactiveColor
        border.width: CcMetrics.surfaceBorderWidth
        border.color: CcMetrics.tileInactiveBorderColor
        visible: root.tall && !root.isPaper
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: root.contentPadding

        DActionButton {
            id: action
            objectName: "sliderAction"
            visible: root.showLeadingAction
            x: root.vertical ? (parent.width - width) / 2 : (root.LayoutMirroring.enabled ? parent.width - width : 0)
            y: root.vertical ? parent.height - height : (root.tall ? 0 : (parent.height - height) / 2)
            buttonSize: root.actionSize
            circular: !root.isPaper
            backgroundColor: root.isAdwaita ? "transparent" : (root.isMaterial && !root.tall ? CcMetrics.tileInactiveColor : CcMetrics.iconBoxInactiveColor)
            border.width: (root.isPaper || root.isAdwaita) ? (root.isPaper ? DesignSystem.borderWidth : 0) : CcMetrics.surfaceBorderWidth
            border.color: root.isPaper ? DesignSystem.borderStrong : (root.isAdwaita ? "transparent" : CcMetrics.iconBoxInactiveBorderColor)
            iconName: root.iconName
            iconSize: CcMetrics.iconBoxIconSize
            iconColor: !root.isMaterial && root.muted ? CcMetrics.tileInactiveSubtitle : CcMetrics.tileInactiveContent
            enabled: root.showLeadingAction && root.sliderEnabled && root.interactive
            tooltipText: root.iconTooltip || root.iconLabel
            Accessible.name: root.iconLabel
            onClicked: root.iconClicked()
        }

        DActionButton {
            id: detailAction
            objectName: "sliderDetailAction"
            visible: root.showTrailingDetail
            x: root.vertical ? (parent.width - width) / 2 : (root.LayoutMirroring.enabled ? 0 : parent.width - width)
            y: root.vertical ? 0 : (root.tall ? (action.height - height) / 2 : (parent.height - height) / 2)
            buttonSize: root.detailButtonSize
            circular: true
            backgroundColor: "transparent"
            border.width: 0
            iconName: I18n.isRtl ? "chevron_left" : "chevron_right"
            iconSize: Theme.iconSizeSmall
            iconColor: CcMetrics.tileInactiveSubtitle
            enabled: root.showTrailingDetail && root.interactive
            tooltipText: root.detailLabel
            Accessible.name: root.detailLabel
            onClicked: root.expandClicked()
        }

        StyledText {
            id: paperValueReadout
            objectName: "sliderInlineValue"
            visible: root.showPaperReadout
            width: Math.max(Theme.buttonHeightXS, Math.ceil(readoutMetrics.advanceWidth) + Theme.spacingXS)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.displayedValueText
            font.pixelSize: Theme.fontSizeSmall
            font.weight: CcMetrics.controlFontWeight
            color: !root.sliderEnabled ? Theme.onSurface_38 : (root.isBoosted ? Theme.primary : CcMetrics.tileInactiveContent)
            horizontalAlignment: Text.AlignHCenter
            font.hintingPreference: Font.PreferFullHinting
        }

        Column {
            id: labels
            anchors.left: (root.vertical || root.useInsetIcon) ? parent.left : action.right
            anchors.leftMargin: (root.vertical || root.useInsetIcon) ? 0 : Theme.spacingM
            anchors.right: root.showTrailingDetail && !root.vertical ? detailAction.left : parent.right
            anchors.rightMargin: root.showTrailingDetail && !root.vertical ? Theme.spacingXS : 0
            y: root.vertical ? (root.showTrailingDetail ? detailAction.height + Theme.spacingXS : 0) : (root.useInsetIcon ? 0 : (action.height - height) / 2)
            spacing: Theme.spacingXXS
            visible: root.tall

            StyledText {
                width: parent.width
                text: root.sliderLabel
                font.pixelSize: CcMetrics.denseTileText ? Theme.fontSizeMedium : Theme.fontSizeLarge
                font.weight: CcMetrics.controlFontWeight
                color: root.sliderEnabled ? CcMetrics.tileInactiveContent : Theme.onSurface_38
                elide: Text.ElideRight
                visible: root.showLabel
            }

            StyledText {
                width: parent.width
                text: root.displayedValueText
                font.pixelSize: root.vertical ? Theme.fontSizeLarge : (CcMetrics.denseTileText ? Theme.fontSizeSmall : Theme.fontSizeMedium)
                font.weight: root.isPaper ? Font.Bold : Font.Normal
                color: !root.sliderEnabled ? Theme.onSurface_38 : (root.isBoosted ? Theme.primary : CcMetrics.tileInactiveSubtitle)
                horizontalAlignment: root.vertical ? Text.AlignHCenter : Text.AlignLeft
                visible: root.showNumber
            }
        }

        Rectangle {
            visible: root.tall && root.isPaper && !root.vertical
            anchors.left: parent.left
            anchors.right: parent.right
            y: (root.useInsetIcon ? labels.height : Math.max(action.height, labels.height)) + Math.round(Theme.spacingM / 2)
            height: DesignSystem.dividerWidth
            color: CcMetrics.rowDividerColor
        }

        Item {
            id: trackArea
            objectName: "sliderTrackArea"
            readonly property real topEdge: {
                if (root.vertical)
                    return (root.showTrailingDetail ? detailAction.height + Theme.spacingXS : 0) + (root.showNumber ? labels.height + Theme.spacingS : 0);
                if (!root.tall)
                    return 0;
                return (root.useInsetIcon ? labels.height : Math.max(action.height, labels.height)) + Theme.spacingM;
            }
            readonly property real bottomEdge: (root.vertical && root.showLeadingAction) ? action.y - Theme.spacingS : parent.height
            anchors.left: parent.left
            anchors.leftMargin: (root.tall || root.useEmbeddedIcon) ? 0 : root.expressive ? root.endInset : action.width + Theme.spacingS
            anchors.right: parent.right
            anchors.rightMargin: (root.tall || root.useEmbeddedIcon) ? 0 : ((root.isMaterial ? root.endInset : 0) + (root.showTrailingDetail ? detailAction.width + Theme.spacingXS : 0) + (root.showPaperReadout ? paperValueReadout.width + Theme.spacingS : 0))
            y: topEdge
            height: Math.max(0, bottomEdge - topEdge)

            DSlider {
                id: slider
                anchors.centerIn: parent
                width: root.vertical ? parent.height : parent.width
                rotation: root.vertical ? -90 : 0
                LayoutMirroring.enabled: !root.vertical && I18n.isRtl
                enabled: root.sliderEnabled && root.interactive
                embeddedCapsule: root.useEmbeddedIcon
                notebookStyle: root.isPaper
                handleGap: root.isAdwaita ? 0 : -1
                referenceValue: root.isMaterial ? -1 : root.referenceValue
                fillColor: root.resolvedFillColor
                fillTextColor: root.isMaterial ? Theme.onPrimary : root.resolvedFillTextColor
                trackColor: root.resolvedTrackColor
                trackTextColor: root.isMaterial ? Theme.onSecondaryContainer : root.resolvedTrackTextColor
                handleColor: root.isTahoe ? root.tahoeThumbColor : "transparent"
                handleBorderColor: root.isTahoe ? root.tahoeThumbBorderColor : "transparent"
                insetIcon: root.useInsetIcon ? root.iconName : ""
                insetIconRotation: root.vertical ? 90 : 0
                insetIconPosition: "start"
                insetIconClickable: root.useInsetIcon
                insetIconLabel: root.iconLabel
                insetIconTooltip: root.iconTooltip || root.iconLabel
                insetIconOnFillColor: root.resolvedFillTextColor
                insetIconOnThumbColor: root.resolvedThumbTextColor
                insetIconOnTrackColor: root.resolvedTrackTextColor
                referenceColorOnFill: root.isTahoe ? Theme.withAlpha(root.resolvedFillTextColor, 0.48) : "transparent"
                referenceColorOnTrack: root.isTahoe ? Theme.withAlpha(root.resolvedTrackTextColor, 0.48) : "transparent"
                size: {
                    if (!root.tall)
                        return "s";
                    const extent = root.vertical ? trackArea.width : trackArea.height;
                    if (extent >= Theme.sliderHandleHeightXL + Theme.spacingXS)
                        return "xl";
                    if (extent >= Theme.sliderHandleHeightL + Theme.spacingXS)
                        return "l";
                    if (extent >= Theme.sliderHandleHeightM || Theme.densityLevel >= 0)
                        return "m";
                    return "s";
                }
                Accessible.name: root.sliderLabel
                showValue: !root.vertical && !root.showPaperReadout
                onInsetIconClicked: root.iconClicked()
                onSliderValueChanged: newValue => root.sliderValueChanged(newValue)

                Binding on trackHeight {
                    when: root.isTahoe
                    value: root.tahoeTrackHeight
                    restoreMode: Binding.RestoreBinding
                }

                Binding on handleHeight {
                    when: root.isTahoe
                    value: root.tahoeTrackHeight
                    restoreMode: Binding.RestoreBinding
                }

                Binding on trackHeight {
                    when: !root.tall && !root.small && root.isMaterial
                    value: CcMetrics.stripTrackHeight
                    restoreMode: Binding.RestoreBinding
                }

                Binding on handleHeight {
                    when: !root.tall && !root.small && root.isMaterial
                    value: CcMetrics.stripHandleHeight
                    restoreMode: Binding.RestoreBinding
                }

                Binding on insetIconSize {
                    when: root.isTahoe
                    value: SliderStyle.tahoeIconSize(root.tahoeTrackHeight, Theme.iconSizeSmall, Theme.iconSizeMedium)
                    restoreMode: Binding.RestoreBinding
                }

                Binding on trackHeight {
                    when: root.isPaper
                    value: root.paperTrackExtent
                    restoreMode: Binding.RestoreBinding
                }

                Binding on handleHeight {
                    when: root.isPaper
                    value: root.paperHandleExtent
                    restoreMode: Binding.RestoreBinding
                }

                Binding on insetIconSize {
                    when: !root.tall && !root.small && root.isMaterial
                    value: Math.min(CcMetrics.iconBoxIconSize, CcMetrics.stripTrackHeight - Theme.spacingXS * 2)
                    restoreMode: Binding.RestoreBinding
                }
            }
        }
    }
}

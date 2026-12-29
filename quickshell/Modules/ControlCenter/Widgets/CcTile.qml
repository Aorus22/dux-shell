import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets
import "../../../DCommon/Common/Contrast.js" as Contrast

Item {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    property var widgetData: ({})
    property var widgetDef: null
    property var host: null
    property bool live: true
    property string iconName: ""
    property string title: ""
    property string subtitle: ""
    // Dense pills drop the subtitle, so tiles whose title is a bare state name themselves here.
    property string denseTitle: ""
    property bool active: false
    property real columns: 4
    property real rows: 1
    property bool compact: columns <= 2 && rows === 1
    property bool small: false
    // Set by a background-less Quick tiles group.
    property bool bare: false
    // Optional semantic role ("primary", "secondary", "tertiary", "info", "success", "warning", "error").
    property string accentRole: "primary"

    readonly property bool styleAdwaita: CcMetrics.isAdwaita
    readonly property bool styleMaterial: CcMetrics.isMaterial
    readonly property bool styleTahoe: CcMetrics.isTahoe
    readonly property bool stylePaper: CcMetrics.isPaper
    readonly property bool paperActive: stylePaper && !root.bare
    readonly property real paperSeed: root.title.length * 7 + root.iconName.length * 3

    readonly property color semanticAccent: {
        switch (root.accentRole) {
        case "info":
            return Theme.info;
        case "success":
            return Theme.success;
        case "warning":
            return Theme.warning;
        case "error":
            return Theme.error;
        case "secondary":
            return Theme.secondary;
        case "tertiary":
            return Theme.tertiary;
        default:
            return Theme.primary;
        }
    }
    readonly property color semanticAccentContent: Contrast.readableOn(semanticAccent, [Theme.onPrimary, Theme.surfaceContainerLowest, Theme.surface, Theme.onSurface])
    readonly property color adwaitaActiveFill: Theme.primary
    readonly property color adwaitaOnActive: Contrast.readableOn(adwaitaActiveFill, [Theme.onPrimary, Theme.surfaceContainerLowest, Theme.surface, Theme.onSurface])

    property real quickContentWidth: 0
    readonly property real quickWidth: Math.max(bare ? CcMetrics.quickBareWidth : CcMetrics.iconBoxSize, quickContentWidth + (bare ? CcMetrics.quickBarePadding : Theme.spacingM * 2))
    property real bodyInset: small ? Math.max(0, (height - CcMetrics.iconBoxSize) / 2) : 0
    readonly property real bodyHeight: height - bodyInset * 2
    property bool toggle: !opensPage
    property Component expandedContent: null
    // Replaces the icon and labels inside the body; the chrome, focus and activation stay.
    property Component bodyContent: null
    property Component iconContent: null
    property real expandedMinimumHeight: CcMetrics.rowHeight
    readonly property Item expandedItem: expandedLoader.item
    readonly property bool expanded: expandedContent !== null && width >= CcMetrics.expandedTileMinWidth && height >= headerHeight + expandedMinimumHeight + tilePadding * 2 + Theme.spacingM

    readonly property bool isSplitCandidate: showExpand && !opensPage && !compact && !bare && !expanded && bodyContent === null
    // Adwaita and Paper expose a dedicated split chevron segment; Tahoe keeps classic circle-toggle + row-disclosure.
    readonly property bool hasSplitTarget: isSplitCandidate && (styleAdwaita || stylePaper) && width >= CcMetrics.tileHeight * 2.15
    readonly property bool iconToggle: styleMaterial ? showExpand && toggle : tahoeIconToggle
    readonly property bool tahoeIconToggle: showExpand && toggle && !opensPage && !compact && styleTahoe && bodyContent === null
    readonly property bool showsExpandedDetailButton: !styleMaterial && expanded && showExpand && !opensPage && !bare
    readonly property bool showsDisclosureChevron: !styleMaterial && !compact && (!bare || tahoeIconToggle) && !bodyContent && ((opensPage && !expanded && !stacked && (!narrow || width >= CcMetrics.tileHeight * 2.0)) || (styleTahoe && showExpand && !expanded && !stacked && (!narrow || width >= CcMetrics.tileHeight * 2.0)))
    readonly property bool showsTallDisclosure: !styleMaterial && !compact && !bare && !bodyContent && stacked && (showExpand || opensPage)
    readonly property real expandTargetWidth: {
        if (!hasSplitTarget)
            return 0;
        if (styleAdwaita)
            return Math.min(Math.max(Theme.buttonHeightXS + Theme.spacingXS, bodyHeight * 0.68), width * 0.28);
        return Math.min(Math.max(Theme.buttonHeightXS, bodyHeight * 0.60), width * 0.26);
    }
    readonly property real disclosureSlotWidth: showsDisclosureChevron ? (Theme.iconSizeSmall + Theme.spacingXS) : 0
    readonly property real paperStripeWidth: stylePaper && !compact && !small && !bare && bodyContent === null ? Theme.spacingXS : 0
    readonly property real paperStripeOffset: paperStripeWidth > 0 ? paperStripeWidth + Theme.spacingXS : 0

    readonly property real tilePadding: tall && !narrow ? CcMetrics.tallTilePadding : small ? CcMetrics.smallTilePadding : (styleTahoe ? Math.max(Theme.spacingXS + Theme.spacingXXS, CcMetrics.tilePadding - Theme.spacingXXS) : CcMetrics.tilePadding)
    readonly property real innerContentWidth: Math.max(0, width - (hasSplitTarget ? expandTargetWidth : 0) - tilePadding * 2 - paperStripeOffset)
    readonly property real baseIconExtent: {
        if (styleMaterial)
            return Math.min(Math.max(CcMetrics.touchTarget, CcMetrics.iconBoxSize), bodyHeight - tilePadding * 2, width - tilePadding * 2);
        const cap = Math.min(bodyHeight - tilePadding * 2, innerContentWidth);
        if (styleAdwaita && !compact && !bare)
            return Math.min(CcMetrics.tileIconSize + Theme.spacingS, cap);
        if (styleTahoe && !compact && !bare)
            return Math.min(Math.round(Math.min(CcMetrics.touchTarget, bodyHeight - tilePadding * 2) * (CcMetrics.dense ? 0.82 : 0.78) * CcMetrics.iconScale), cap);
        return Math.min(CcMetrics.tileBadgeSize, cap);
    }
    readonly property real iconExtent: stacked ? Math.max(0, Math.min(baseIconExtent, height - tilePadding * 2 - Theme.spacingS - titleLabel.implicitHeight)) : baseIconExtent
    readonly property real headerHeight: Math.max(baseIconExtent, (denseText ? Theme.fontSizeMedium + Theme.fontSizeSmall : Theme.fontSizeLarge + Theme.fontSizeMedium) + Theme.spacingS)
    readonly property bool stacked: tall && !expanded && width <= height
    readonly property bool narrow: width < CcMetrics.expandedTileMinWidth
    readonly property bool denseText: narrow || small || CcMetrics.denseTileText
    readonly property real labelHeight: titleLabel.implicitHeight + (showSubtitle ? Theme.spacingXXS + subtitleLabel.implicitHeight : 0)
    readonly property real textGap: {
        if (styleAdwaita)
            return Theme.spacingS + Theme.spacingXXS;
        if (styleTahoe)
            return Theme.spacingS + Theme.spacingXXS;
        return CcMetrics.tileTextGap;
    }
    readonly property bool densePill: CcMetrics.dense && !tall && !expanded
    readonly property bool showSubtitle: {
        if (subtitle === "")
            return false;
        if (stacked)
            return height - tilePadding * 2 >= iconExtent + Theme.spacingS + titleLabel.implicitHeight + Theme.spacingXXS + subtitleLabel.implicitHeight;
        // Accessible.description still carries the hidden subtitle.
        if (densePill)
            return false;
        // Shrunk rows can overflow at larger font scales; small tiles keep their box.
        if (!CcMetrics.denseTileText || small)
            return true;
        return (expanded ? headerHeight : bodyHeight - tilePadding * 2) >= titleLabel.implicitHeight + Theme.spacingXXS + subtitleLabel.implicitHeight;
    }
    property bool showExpand: false
    property bool opensPage: false
    property color restIconColor: CcMetrics.tileInactiveContent
    property Component tallContent: null
    // The tile's own state. The island disables a face while it fades in, and that must not restyle the tile.
    property bool available: true
    property bool interactive: true
    property bool iconBlinking: false
    property bool tooltips: true
    property real iconRotation: 0

    signal clicked
    signal expandClicked
    signal wheel(var wheelEvent)

    readonly property bool tall: height >= CcMetrics.gridRowUnit * 2
    readonly property bool showsActive: active && interactive
    property bool acceptsInput: interactive && enabled

    // Style-driven structural icon container:
    // - Adwaita: bare glyph directly on pill (no circle box)
    // - Material: separate icon toggle for expandable tiles
    // - Tahoe: always-present semantic circular badge on non-compact tiles
    // - Paper: square deckled ink stamp badge
    readonly property bool hasIconBox: styleMaterial ? (showExpand || opensPage || expanded) && !compact : !compact && !styleAdwaita && (!bare || tahoeIconToggle)

    readonly property bool tahoeSemanticBadge: styleTahoe && CcMetrics.tahoeSemantic
    readonly property bool bodyActive: {
        if (styleMaterial)
            return showsActive && !hasIconBox && !bare;
        if (!showsActive || bare)
            return false;
        if (styleTahoe && CcMetrics.tahoeSemantic)
            return false;
        return true;
    }

    readonly property real restRadius: {
        if (styleAdwaita) {
            if (tall || expanded)
                return Math.min(DesignSystem.cardRadius + Theme.spacingXS, width / 2, bodyHeight / 2);
            return Math.min(width, bodyHeight) / 2;
        }
        if (styleMaterial)
            return CcMetrics.tileRadius(width, height, bodyHeight);
        if (styleTahoe) {
            if (compact)
                return Math.min(width, bodyHeight) / 2;
            if (tall || expanded)
                return Math.min(DesignSystem.cardRadius + Theme.spacingXXS, width / 2, bodyHeight / 2);
            return Math.min(DesignSystem.cardRadius, bodyHeight * 0.38);
        }
        return CcMetrics.tileRadiusFor(width, bodyHeight, tall);
    }

    readonly property bool pressed: bodyLayer.pressed || boxLayer.pressed
    // The loader sizes and configures a tile after it is built, which is not a change to animate.
    property bool settled: false
    readonly property bool morphs: settled && CcMetrics.animationsEnabled

    function settle() {
        settled = true;
    }

    Component.onCompleted: Qt.callLater(settle)
    readonly property color bodyColor: {
        if (bare)
            return "transparent";
        if (!available)
            return Theme.onSurface_12;
        if (styleAdwaita)
            return bodyActive ? adwaitaActiveFill : (CcMetrics.isLight ? Theme.surfaceContainerLowest : Theme.withAlpha(Theme.onSurface, 0.09));
        if (styleTahoe) {
            if (showsActive && CcMetrics.tahoeSemantic)
                return Theme.macGlassControlFillStrong;
            return bodyActive ? CcMetrics.tileActiveColor : CcMetrics.tileInactiveColor;
        }
        return bodyActive ? CcMetrics.tileActiveColor : CcMetrics.tileInactiveColor;
    }

    readonly property color bodyBorderColor: {
        if (!available)
            return Theme.outlineMedium;
        if (styleAdwaita)
            return bodyActive ? "transparent" : DesignSystem.borderColor;
        if (styleMaterial)
            return Theme.outlineMedium;
        if (styleTahoe) {
            if (compact && showsActive && CcMetrics.tahoeSemantic)
                return Theme.withAlpha(semanticAccent, 0.35);
            return showsActive ? (CcMetrics.tahoeSemantic ? Theme.macGlassBorderStrong : CcMetrics.tileActiveBorderColor) : Theme.macGlassBorderColor;
        }
        return bodyActive ? CcMetrics.tileActiveBorderColor : CcMetrics.tileInactiveBorderColor;
    }

    readonly property real bodyBorderWidth: {
        if (root.bare || root.paperActive)
            return 0;
        if (styleAdwaita && bodyActive)
            return 0;
        if (styleAdwaita || styleTahoe)
            return DesignSystem.borderWidth;
        return CcMetrics.surfaceBorderWidth;
    }

    readonly property color contentColor: {
        if (!available)
            return Theme.onSurface_38;
        if (styleAdwaita)
            return bodyActive ? adwaitaOnActive : DesignSystem.textColor;
        return bodyActive ? CcMetrics.tileActiveContent : CcMetrics.tileInactiveContent;
    }

    readonly property color subtitleColor: {
        if (!available)
            return Theme.onSurface_38;
        if (styleAdwaita)
            return bodyActive ? Theme.withAlpha(adwaitaOnActive, 0.84) : DesignSystem.textMuted;
        if (styleMaterial)
            return bodyActive ? CcMetrics.tileActiveContent : CcMetrics.tileInactiveSubtitle;
        return bodyActive ? CcMetrics.tileActiveSubtitle : CcMetrics.tileInactiveSubtitle;
    }

    readonly property color iconColor: {
        if (!available)
            return Theme.onSurface_38;
        if (styleMaterial && hasIconBox)
            return showsActive ? CcMetrics.tileActiveContent : CcMetrics.tileInactiveContent;
        if (bare && !tahoeIconToggle && showsActive)
            return styleTahoe && CcMetrics.tahoeSemantic ? semanticAccent : CcMetrics.bareActiveIcon;
        if (bare && !tahoeIconToggle && toggle)
            return CcMetrics.tileInactiveContent;
        if (styleTahoe && CcMetrics.tahoeSemantic) {
            if (showsActive)
                return semanticAccentContent;
            return Theme.withAlpha(Theme.macGlassTextColor, CcMetrics.isLight ? 0.78 : 0.84);
        }
        if (styleAdwaita)
            return bodyActive ? adwaitaOnActive : DesignSystem.textColor;
        if (styleMaterial)
            return bodyActive ? CcMetrics.tileActiveContent : root.restIconColor;
        if (stylePaper)
            return showsActive ? Theme.primary : DesignSystem.textColor;
        return bodyActive ? CcMetrics.tileActiveIcon : root.restIconColor;
    }

    readonly property color iconBoxColor: {
        if (!available)
            return Theme.onSurface_12;
        if (styleTahoe && CcMetrics.tahoeSemantic)
            return showsActive ? semanticAccent : CcMetrics.iconBoxInactiveColor;
        if (stylePaper)
            return showsActive ? Theme.withAlpha(Theme.primary, CcMetrics.isLight ? 0.18 : 0.24) : "transparent";
        return showsActive ? CcMetrics.iconBoxActiveColor : CcMetrics.iconBoxInactiveColor;
    }

    readonly property color iconBoxBorderColor: {
        if (!available)
            return Theme.outlineMedium;
        if (styleTahoe && CcMetrics.tahoeSemantic)
            return showsActive ? Theme.withAlpha(semanticAccent, 0.35) : Theme.macGlassBorderColor;
        if (styleMaterial)
            return Theme.outlineMedium;
        if (stylePaper)
            return DesignSystem.borderStrong;
        return showsActive ? CcMetrics.iconBoxActiveBorderColor : CcMetrics.iconBoxInactiveBorderColor;
    }

    readonly property color compactFillColor: {
        if (bare || !available || !compact)
            return bodyColor;
        if (styleTahoe && CcMetrics.tahoeSemantic && showsActive)
            return semanticAccent;
        return bodyColor;
    }

    readonly property color splitDividerColor: {
        if (styleAdwaita)
            return Theme.withAlpha(root.contentColor, root.bodyActive ? 0.24 : 0.14);
        if (styleMaterial)
            return Theme.withAlpha(root.contentColor, root.bodyActive ? 0.18 : 0.11);
        if (stylePaper)
            return Theme.withAlpha(DesignSystem.borderStrong, 0.45);
        return "transparent";
    }

    readonly property real resolvedIconBoxRadius: {
        if (styleMaterial)
            return CcMetrics.pillRadius(CcMetrics.iconBoxSize, CcMetrics.iconBoxSize);
        if (stylePaper)
            return Math.min(DesignSystem.controlRadius, baseIconExtent / 2);
        return baseIconExtent / 2;
    }

    property real bodyRadius: bodyLayer.pressed && Theme.shapeMorph ? Math.min(Theme.cornerRadiusM, width / 2, bodyHeight / 2) : restRadius
    property real iconBoxRadius: boxLayer.pressed && Theme.shapeMorph && styleMaterial ? Math.min(Theme.cornerRadiusS, CcMetrics.iconBoxSize / 2) : resolvedIconBoxRadius

    readonly property bool bodyRoutesToExpand: styleMaterial ? showExpand && !compact && !opensPage : tahoeIconToggle && !expanded
    readonly property bool bodyIsCheckable: toggle && !opensPage && !bodyRoutesToExpand

    width: parent?.width ?? 0
    height: CcMetrics.tileHeight
    enabled: available
    activeFocusOnTab: acceptsInput
    Accessible.role: bodyIsCheckable ? Accessible.CheckBox : Accessible.Button
    Accessible.checkable: bodyIsCheckable
    Accessible.checked: active
    Accessible.name: title
    Accessible.description: subtitle
    Accessible.onPressAction: activate()
    Accessible.onToggleAction: {
        if (bodyIsCheckable)
            activate();
    }

    function activate() {
        if (!acceptsInput)
            return;
        if (bodyRoutesToExpand) {
            expandClicked();
            return;
        }
        clicked();
    }

    function expand() {
        if (!acceptsInput || (!showExpand && !opensPage))
            return;
        expandClicked();
    }

    Keys.onPressed: event => {
        if (!acceptsInput)
            return;
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_Return:
        case Qt.Key_Enter:
            root.activate();
            event.accepted = true;
            break;
        }
    }

    // Animated so a half-row resize reads as the body shrinking.
    Behavior on bodyInset {
        enabled: root.morphs
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    Behavior on bodyRadius {
        enabled: root.morphs
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }
    }

    Behavior on iconBoxRadius {
        enabled: root.morphs
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }
    }

    Rectangle {
        id: body

        anchors.fill: parent
        anchors.topMargin: root.bodyInset
        anchors.bottomMargin: root.bodyInset
        radius: root.bodyRadius
        color: root.paperActive ? "transparent" : (root.compact ? root.compactFillColor : root.bodyColor)
        border.width: root.bodyBorderWidth
        border.color: root.bodyBorderColor
        clip: root.styleTahoe && !root.bare && !root.paperActive

        PaperCutout {
            anchors.fill: parent
            visible: root.paperActive
            circular: root.compact && width <= height * 1.15
            fillColor: root.bodyColor
            outlined: true
            stateColor: root.contentColor
            stateAlpha: bodyLayer.stateAlpha
            seed: root.paperSeed
            z: -1
        }

        // Paper notebook margin stripe (flips cleanly in RTL via anchors.left).
        Rectangle {
            id: paperMarginStripe
            visible: root.paperStripeWidth > 0
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingXS + Theme.spacingXXS
            anchors.verticalCenter: parent.verticalCenter
            width: root.paperStripeWidth
            height: Math.max(Theme.spacingS, parent.height - Theme.spacingS * 2)
            radius: width / 2
            color: root.showsActive ? Theme.primary : Theme.withAlpha(DesignSystem.borderStrong, 0.48)
            z: 0
        }

        // Tahoe liquid glass specular top-edge highlight.
        Rectangle {
            id: tahoeSpecularRim
            visible: root.styleTahoe && !root.bare && !root.paperActive && !root.compact
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: Math.min(root.bodyRadius, parent.width * 0.25)
            anchors.rightMargin: Math.min(root.bodyRadius, parent.width * 0.25)
            height: 1
            color: Theme.withAlpha(Theme.surfaceContainerLowest, CcMetrics.isLight ? 0.65 : (bodyLayer.hovered ? 0.30 : 0.18))
            z: 1
        }

        Behavior on color {
            enabled: root.morphs
            ColorAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }

        StateLayer {
            id: bodyLayer
            paperMode: root.paperActive
            enabled: root.acceptsInput
            disabled: !root.acceptsInput
            anchors.fill: parent
            anchors.rightMargin: root.hasSplitTarget ? root.expandTargetWidth : 0
            anchors.bottomMargin: root.expanded ? root.height - root.headerHeight - root.tilePadding * 2 : 0
            stateColor: root.compact && root.styleTahoe && root.showsActive && CcMetrics.tahoeSemantic ? root.semanticAccentContent : root.contentColor
            cornerRadius: root.bodyRadius
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            topLeftRadius: I18n.isRtl && root.hasSplitTarget ? 0 : root.bodyRadius
            bottomLeftRadius: I18n.isRtl && root.hasSplitTarget ? 0 : root.bodyRadius
            topRightRadius: !I18n.isRtl && root.hasSplitTarget ? 0 : root.bodyRadius
            bottomRightRadius: !I18n.isRtl && root.hasSplitTarget ? 0 : root.bodyRadius
            tooltipText: root.tooltips && root.compact ? [root.title, root.subtitle].filter(text => text !== "").join(" · ") : ""
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    root.expand();
                    return;
                }
                root.activate();
            }
            onPressAndHold: root.expand()
            onWheel: wheelEvent => {
                wheelEvent.accepted = false;
                root.wheel(wheelEvent);
            }
        }

        FocusRing {
            radius: root.bodyRadius + Theme.focusRingOffset
            visible: root.activeFocus
        }

        // Dedicated split-pill chevron/detail target (Adwaita, Material, Paper).
        Rectangle {
            id: splitDivider
            visible: root.hasSplitTarget
            anchors.right: expandButton.left
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: root.stylePaper ? Math.max(Theme.spacingM, parent.height - Theme.spacingS * 2) : Math.round(root.bodyHeight * 0.50)
            color: root.splitDividerColor
            z: 2
        }

        Item {
            id: expandButton
            objectName: "tileExpandButton"
            visible: root.hasSplitTarget
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: root.expandTargetWidth
            z: 2
            activeFocusOnTab: root.hasSplitTarget && root.acceptsInput
            Accessible.role: Accessible.Button
            Accessible.name: root.title !== "" ? I18n.tr("Details") + " · " + root.title : I18n.tr("Details")
            Accessible.ignored: !root.hasSplitTarget
            Accessible.onPressAction: root.expand()

            Keys.onPressed: event => {
                if (!root.acceptsInput)
                    return;
                switch (event.key) {
                case Qt.Key_Space:
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    root.expand();
                    event.accepted = true;
                    break;
                }
            }

            StateLayer {
                id: expandLayer
                paperMode: false
                enabled: root.hasSplitTarget && root.acceptsInput
                disabled: !root.acceptsInput
                stateColor: root.contentColor
                cornerRadius: root.bodyRadius
                topLeftRadius: !I18n.isRtl ? 0 : root.bodyRadius
                bottomLeftRadius: !I18n.isRtl ? 0 : root.bodyRadius
                topRightRadius: I18n.isRtl ? 0 : root.bodyRadius
                bottomRightRadius: I18n.isRtl ? 0 : root.bodyRadius
                tooltipText: root.tooltips ? I18n.tr("Details") : ""
                onClicked: root.expand()
            }

            DIcon {
                anchors.centerIn: parent
                name: I18n.isRtl ? "chevron_left" : "chevron_right"
                size: root.styleAdwaita ? Theme.iconSizeMedium : Theme.iconSizeSmall
                color: root.contentColor
                opacity: root.available ? (expandLayer.hovered || expandButton.activeFocus ? 1.0 : 0.85) : 0.45
            }

            FocusRing {
                radius: Math.min(root.bodyRadius, Theme.cornerRadiusM)
                visible: expandButton.activeFocus
            }
        }

        DIcon {
            id: compactIcon
            anchors.centerIn: parent
            name: root.iconName
            size: root.small ? CcMetrics.iconBoxIconSize : CcMetrics.tileIconSize
            color: root.iconColor
            filled: root.showsActive
            rotation: root.iconRotation
            visible: root.compact && root.bodyContent === null && root.iconContent === null

            DBlink {
                target: compactIcon
                running: root.iconBlinking && root.compact && root.visible && root.live
            }
        }

        Loader {
            anchors.centerIn: parent
            active: root.compact && root.bodyContent === null && root.iconContent !== null
            sourceComponent: root.iconContent
        }

        Loader {
            id: bodyLoader
            anchors.fill: parent
            active: root.bodyContent !== null
            sourceComponent: root.bodyContent
        }

        Item {
            id: content
            anchors.fill: parent
            anchors.margins: root.tilePadding
            anchors.leftMargin: root.tilePadding + root.paperStripeOffset
            anchors.rightMargin: root.tilePadding + (root.hasSplitTarget ? root.expandTargetWidth : 0)
            visible: !root.compact && root.bodyContent === null

            Rectangle {
                id: iconBox
                objectName: "tileIconBox"

                readonly property bool showBoxVisual: root.hasIconBox && (root.styleMaterial || root.iconContent === null)

                x: root.stacked && root.narrow ? (parent.width - width) / 2 : root.LayoutMirroring.enabled ? parent.width - width : 0
                y: root.stacked ? (root.styleAdwaita || root.stylePaper ? 0 : Math.max(0, (parent.height - height - Theme.spacingS - root.labelHeight) / 2)) : root.expanded ? (root.styleMaterial ? 0 : (root.headerHeight - height) / 2) : (parent.height - height) / 2
                width: root.iconExtent
                height: width
                radius: root.hasIconBox ? root.iconBoxRadius : 0
                color: (showBoxVisual && !root.paperActive) ? root.iconBoxColor : "transparent"
                border.width: (showBoxVisual && !root.paperActive && root.iconBoxBorderColor.a > 0) ? (root.styleTahoe ? 1 : CcMetrics.surfaceBorderWidth) : 0
                border.color: root.iconBoxBorderColor

                PaperCutout {
                    anchors.fill: parent
                    visible: root.paperActive && iconBox.showBoxVisual
                    circular: false
                    fillColor: root.iconBoxColor
                    outlined: true
                    stateColor: root.iconColor
                    stateAlpha: boxLayer.stateAlpha
                    seed: root.paperSeed + 1
                    z: -1
                }

                activeFocusOnTab: root.iconToggle && root.acceptsInput
                Accessible.role: root.toggle ? Accessible.CheckBox : Accessible.Button
                Accessible.name: root.title
                Accessible.description: root.subtitle
                Accessible.checkable: root.toggle
                Accessible.checked: root.active
                Accessible.ignored: !root.iconToggle
                Accessible.onPressAction: activate()
                Accessible.onToggleAction: activate()

                function activate() {
                    if (root.acceptsInput && root.toggle)
                        root.clicked();
                }

                Keys.onPressed: event => {
                    if (!root.acceptsInput || !root.toggle)
                        return;
                    switch (event.key) {
                    case Qt.Key_Space:
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        activate();
                        event.accepted = true;
                        break;
                    }
                }

                DIcon {
                    id: tileIcon
                    anchors.centerIn: parent
                    name: root.iconName
                    size: root.hasIconBox ? CcMetrics.iconBoxIconSize : CcMetrics.tileIconSize
                    color: root.iconColor
                    filled: root.showsActive
                    rotation: root.iconRotation
                    visible: root.iconContent === null

                    DBlink {
                        target: tileIcon
                        running: root.iconBlinking && !root.compact && root.visible && root.live
                    }
                }

                Loader {
                    anchors.centerIn: parent
                    active: root.iconContent !== null && !root.compact
                    sourceComponent: root.iconContent
                }

                StateLayer {
                    id: boxLayer
                    paperMode: root.paperActive && iconBox.showBoxVisual
                    visible: root.iconToggle
                    enabled: visible && root.acceptsInput
                    disabled: !root.acceptsInput
                    stateColor: root.iconColor
                    cornerRadius: root.iconBoxRadius
                    onClicked: iconBox.activate()
                }

                FocusRing {
                    radius: root.iconBoxRadius + Theme.focusRingOffset
                    visible: iconBox.activeFocus
                }
            }

            // Paper notebook horizontal rule between header row and notes on stacked tall cards.
            Rectangle {
                visible: root.stylePaper && root.stacked && !root.bare
                anchors.left: parent.left
                anchors.right: parent.right
                y: iconBox.y + iconBox.height + Theme.spacingXS + Theme.spacingXXS
                height: 1
                color: Theme.withAlpha(DesignSystem.borderStrong, 0.35)
            }

            Loader {
                id: meterLoader
                anchors.left: iconBox.right
                anchors.leftMargin: root.textGap
                anchors.right: parent.right
                y: iconBox.y
                height: iconBox.height
                active: root.stacked && !root.narrow && root.tallContent !== null
                sourceComponent: root.tallContent
            }

            // Subtle trailing disclosure chevron for page openers & Tahoe glass controls.
            DIcon {
                id: disclosureChevron
                visible: root.showsDisclosureChevron
                anchors.right: parent.right
                anchors.verticalCenter: labels.verticalCenter
                name: I18n.isRtl ? "chevron_left" : "chevron_right"
                size: Theme.iconSizeSmall
                color: root.subtitleColor
                opacity: {
                    if (!root.available)
                        return 0.35;
                    if (root.styleTahoe)
                        return bodyLayer.hovered || root.activeFocus ? 0.90 : (root.opensPage ? 0.45 : 0.38);
                    return bodyLayer.hovered || root.activeFocus ? 0.95 : 0.65;
                }
            }

            // Corner disclosure indicator on stacked tall cards.
            DIcon {
                visible: root.showsTallDisclosure && !root.narrow && root.tallContent === null
                anchors.right: parent.right
                y: iconBox.y + (iconBox.height - height) / 2
                name: I18n.isRtl ? "chevron_left" : "chevron_right"
                size: Theme.iconSizeSmall
                color: root.subtitleColor
                opacity: bodyLayer.hovered || root.activeFocus ? 0.95 : 0.55
            }

            // Header detail button when expanded inline.
            Item {
                id: headerExpandBtn
                visible: root.showsExpandedDetailButton
                anchors.right: parent.right
                y: (root.headerHeight - height) / 2
                width: Math.max(Theme.buttonHeightXXS, root.baseIconExtent * 0.85)
                height: width
                activeFocusOnTab: root.showsExpandedDetailButton && root.acceptsInput
                Accessible.role: Accessible.Button
                Accessible.name: root.title !== "" ? I18n.tr("Details") + " · " + root.title : I18n.tr("Details")
                Accessible.ignored: !root.showsExpandedDetailButton
                Accessible.onPressAction: root.expand()

                StateLayer {
                    paperMode: root.paperActive
                    enabled: root.showsExpandedDetailButton && root.acceptsInput
                    disabled: !root.acceptsInput
                    stateColor: root.contentColor
                    cornerRadius: root.stylePaper ? DesignSystem.controlRadius : width / 2
                    tooltipText: root.tooltips ? I18n.tr("Details") : ""
                    onClicked: root.expand()
                }

                DIcon {
                    anchors.centerIn: parent
                    name: I18n.isRtl ? "chevron_left" : "chevron_right"
                    size: Theme.iconSizeSmall
                    color: root.contentColor
                    opacity: 0.85
                }

                FocusRing {
                    radius: (root.stylePaper ? DesignSystem.controlRadius : width / 2) + Theme.focusRingOffset
                    visible: headerExpandBtn.activeFocus
                }
            }

            Item {
                id: labels
                objectName: "tileLabels"
                readonly property real endReserve: root.showsExpandedDetailButton ? (headerExpandBtn.width + Theme.spacingXS) : root.disclosureSlotWidth
                x: root.stacked || root.LayoutMirroring.enabled ? (root.stacked ? 0 : endReserve) : root.baseIconExtent + root.textGap
                width: root.stacked ? parent.width : Math.max(0, parent.width - root.baseIconExtent - root.textGap - endReserve)
                y: {
                    if (root.stacked)
                        return root.styleAdwaita || root.stylePaper ? Math.max(iconBox.y + iconBox.height + Theme.spacingS, parent.height - height) : iconBox.y + iconBox.height + Theme.spacingS;
                    if (root.expanded)
                        return (root.headerHeight - height) / 2;
                    return (parent.height - height) / 2;
                }
                height: root.labelHeight

                StyledText {
                    id: titleLabel
                    objectName: "tileTitle"
                    width: parent.width
                    text: root.densePill && root.denseTitle !== "" ? root.denseTitle : root.title
                    color: root.contentColor
                    font.pixelSize: root.denseText ? Theme.fontSizeMedium : (root.styleTahoe ? Theme.fontSizeMedium : Theme.fontSizeLarge)
                    font.weight: {
                        if (root.styleAdwaita || root.stylePaper)
                            return DesignSystem.headerFontWeight;
                        return CcMetrics.controlFontWeight;
                    }
                    elide: Text.ElideRight
                    wrapMode: root.stacked ? Text.Wrap : Text.NoWrap
                    maximumLineCount: root.stacked ? 2 : 1
                    horizontalAlignment: root.stacked && root.narrow ? Text.AlignHCenter : Text.AlignLeft
                }

                StyledText {
                    id: subtitleLabel
                    objectName: "tileSubtitle"
                    y: titleLabel.implicitHeight + Theme.spacingXXS
                    width: parent.width
                    text: root.subtitle
                    color: root.subtitleColor
                    font.pixelSize: root.denseText ? Theme.fontSizeSmall : (root.styleTahoe ? Theme.fontSizeSmall : Theme.fontSizeMedium)
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    horizontalAlignment: root.stacked && root.narrow ? Text.AlignHCenter : Text.AlignLeft
                    visible: root.showSubtitle
                }
            }

            // Expanded card separator rule for Paper and Tahoe.
            Rectangle {
                visible: root.expanded && (root.stylePaper || root.styleTahoe)
                anchors.left: parent.left
                anchors.right: parent.right
                y: root.headerHeight + Theme.spacingS * 0.6
                height: 1
                color: root.stylePaper ? Theme.withAlpha(DesignSystem.borderStrong, 0.35) : Theme.macGlassBorderColor
            }

            Loader {
                id: expandedLoader
                objectName: "tileExpandedContent"
                anchors.left: parent.left
                anchors.right: parent.right
                y: root.headerHeight + Theme.spacingM
                height: Math.max(0, parent.height - y)
                active: root.expanded && root.live
                visible: root.expanded
                enabled: root.acceptsInput
                sourceComponent: root.expandedContent
            }
        }
    }

    Binding {
        target: expandedLoader.item
        property: "tile"
        value: root
        when: expandedLoader.item !== null && "tile" in expandedLoader.item
    }

    Binding {
        target: bodyLoader.item
        property: "tile"
        value: root
        when: bodyLoader.item !== null && "tile" in bodyLoader.item
    }
}

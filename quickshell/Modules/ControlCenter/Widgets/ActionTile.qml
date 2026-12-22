import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets

Item {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    property var widgetData: ({})
    property var widgetDef: null
    property var host: null
    property bool live: true
    property bool interactive: true
    property real columns: 1
    property real rows: 1
    property bool compact: columns <= 2 && rows === 1
    property bool small: false
    property bool bare: false
    property bool available: true
    property bool acceptsInput: interactive && enabled

    readonly property string action: widgetData?.id ?? ""
    readonly property bool finishing: action === "edit" && (host?.editMode ?? false)
    readonly property bool isPower: action === "power"
    readonly property bool inGroup: bare || Boolean(widgetData?.group)
    readonly property bool showLabel: !compact && !small && !inGroup && width >= CcMetrics.iconBoxSize * 2.2 && height >= Theme.buttonHeightXS
    readonly property bool paperActive: CcMetrics.isPaper && !inGroup
    readonly property bool paperCircular: !showLabel
    readonly property real paperSeed: (action.length + 1) * 11

    readonly property bool toggle: false
    readonly property bool tooltips: !finishing && !showLabel
    readonly property bool active: finishing
    readonly property string iconName: finishing ? "check" : widgetDef?.icon ?? ""
    readonly property string title: widgetDef?.text ?? ""
    readonly property string subtitle: widgetDef?.description ?? ""
    readonly property color restIconColor: isPower ? Theme.error : CcMetrics.tileInactiveContent

    readonly property real quickContentWidth: CcMetrics.iconBoxIconSize
    readonly property real quickWidth: Math.max(bare ? CcMetrics.quickBareWidth : CcMetrics.iconBoxSize, quickContentWidth + (bare ? CcMetrics.quickBarePadding : Theme.spacingM * 2))
    property real bodyInset: small ? Math.max(0, (height - CcMetrics.iconBoxSize) / 2) : 0
    readonly property real bodyHeight: Math.max(0, height - bodyInset * 2)

    // Standalone slots render compact semantic controls rather than stretched boxes.
    readonly property real controlHeight: {
        if (inGroup)
            return Math.min(bodyHeight, CcMetrics.iconBoxSize);
        if (small)
            return Math.min(bodyHeight, CcMetrics.iconBoxSize);
        if (CcMetrics.isTahoe)
            return Math.min(bodyHeight, Theme.buttonHeightS + Theme.spacingXS);
        if (CcMetrics.isAdwaita)
            return Math.min(bodyHeight, Theme.iconButtonSize);
        if (CcMetrics.isPaper)
            return Math.min(bodyHeight, Theme.iconButtonSize);
        return Math.min(bodyHeight, Theme.iconButtonSize + Theme.spacingXXS);
    }
    readonly property real controlWidth: {
        if (showLabel)
            return Math.min(width, Math.max(controlHeight, labelMetrics.advanceWidth + CcMetrics.iconBoxIconSize + Theme.spacingM * 2 + Theme.spacingXS));
        if (inGroup)
            return Math.min(width, bare ? CcMetrics.quickBareWidth : controlHeight);
        if (CcMetrics.isMaterial)
            return Math.min(width, Math.round(controlHeight * (finishing || isPower ? 1.24 : 1.08)));
        return Math.min(width, controlHeight);
    }

    readonly property real restRadius: {
        if (CcMetrics.isPaper)
            return paperCircular ? Theme.fullRadius(controlWidth, controlHeight) : Math.min(DesignSystem.controlRadius, controlHeight / 2);
        if (CcMetrics.isAdwaita && showLabel)
            return Math.min(DesignSystem.controlRadius, controlHeight / 2);
        return Theme.fullRadius(controlWidth, controlHeight);
    }
    property real bodyRadius: {
        if (stateLayer.pressed && CcMetrics.isMaterial && Theme.shapeMorph)
            return Math.min(Theme.cornerRadiusS, controlWidth / 2, controlHeight / 2);
        return restRadius;
    }

    readonly property color bodyColor: {
        if (!available)
            return Theme.onSurface_12;
        if (inGroup) {
            if (finishing)
                return CcMetrics.isMaterial ? Theme.primary : CcMetrics.iconBoxActiveColor;
            if (isPower && CcMetrics.isMaterial)
                return Theme.withAlpha(Theme.errorContainer, 0.72);
            return "transparent";
        }
        if (finishing) {
            if (CcMetrics.isTahoe && CcMetrics.tahoeSemantic)
                return CcMetrics.iconBoxActiveColor;
            return Theme.primary;
        }
        if (CcMetrics.isMaterial) {
            if (isPower)
                return Theme.errorContainer;
            if (action === "edit")
                return Theme.secondaryContainer;
            return Theme.surfaceContainerHigh;
        }
        if (CcMetrics.isTahoe) {
            if (isPower)
                return Theme.withAlpha(Theme.error, CcMetrics.isLight ? 0.10 : 0.16);
            return Theme.withAlpha(Theme.macGlassTextColor, CcMetrics.isLight ? (CcMetrics.tahoeTinted ? 0.08 : 0.045) : (CcMetrics.tahoeTinted ? 0.12 : 0.075));
        }
        if (CcMetrics.isAdwaita) {
            if (isPower)
                return Theme.withAlpha(Theme.error, CcMetrics.isLight ? 0.11 : 0.16);
            return DesignSystem.controlFill;
        }
        // Paper: quiet unboxed ink stamps except power and active finish.
        if (isPower)
            return Theme.withAlpha(Theme.error, CcMetrics.isLight ? 0.10 : 0.16);
        return "transparent";
    }

    readonly property color bodyBorderColor: {
        if (!available)
            return Theme.outlineMedium;
        if (inGroup)
            return finishing && CcMetrics.isTahoe ? Theme.withAlpha(Theme.primary, 0.36) : "transparent";
        if (finishing)
            return CcMetrics.isTahoe && CcMetrics.tahoeSemantic ? CcMetrics.iconBoxActiveBorderColor : "transparent";
        if (CcMetrics.isMaterial)
            return "transparent";
        if (CcMetrics.isTahoe)
            return isPower ? Theme.withAlpha(Theme.error, 0.24) : (stateLayer.hovered ? Theme.macGlassBorderColor : "transparent");
        if (CcMetrics.isAdwaita)
            return isPower ? Theme.withAlpha(Theme.error, 0.22) : (stateLayer.hovered ? DesignSystem.borderColor : "transparent");
        return isPower ? Theme.error : DesignSystem.borderColor;
    }

    readonly property color contentColor: {
        if (!available)
            return Theme.onSurface_38;
        if (finishing) {
            if (CcMetrics.isTahoe && CcMetrics.tahoeSemantic)
                return Theme.primary;
            if (inGroup && !CcMetrics.isMaterial)
                return Theme.primary;
            return Theme.onPrimary;
        }
        if (CcMetrics.isMaterial) {
            if (isPower)
                return Theme.onErrorContainer;
            if (action === "edit")
                return Theme.onSecondaryContainer;
            return Theme.surfaceText;
        }
        if (isPower)
            return Theme.error;
        return CcMetrics.tileInactiveContent;
    }

    signal clicked
    signal expandClicked
    signal wheel(var wheelEvent)

    width: parent?.width ?? 0
    height: CcMetrics.tileHeight
    enabled: available
    activeFocusOnTab: acceptsInput
    Accessible.role: Accessible.Button
    Accessible.name: finishing ? I18n.tr("Finish") : title
    Accessible.description: subtitle
    Accessible.onPressAction: activate()

    function activate() {
        if (!acceptsInput)
            return;
        clicked();
    }

    onClicked: {
        switch (action) {
        case "lock":
            host?.lockRequested();
            return;
        case "power":
            host?.powerRequested();
            return;
        case "settings":
            host?.settingsRequested();
            return;
        case "edit":
            host?.editRequested();
            return;
        }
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

    Behavior on bodyInset {
        enabled: CcMetrics.animationsEnabled
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    Behavior on bodyRadius {
        enabled: CcMetrics.animationsEnabled
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }
    }

    StyledTextMetrics {
        id: labelMetrics

        font.pixelSize: CcMetrics.isTahoe ? DesignSystem.fontSizeBody : Theme.fontSizeMedium
        font.weight: CcMetrics.controlFontWeight
        text: root.finishing ? I18n.tr("Finish") : root.title
    }

    Rectangle {
        id: controlSurface

        anchors.centerIn: parent
        width: root.controlWidth
        height: root.controlHeight
        radius: root.bodyRadius
        color: root.paperActive ? "transparent" : root.bodyColor
        border.width: (!root.paperActive && root.bodyBorderColor.a > 0) ? 1 : 0
        border.color: root.bodyBorderColor

        PaperCutout {
            anchors.fill: parent
            visible: root.paperActive
            circular: root.paperCircular
            fillColor: root.bodyColor
            outlined: root.isPower || root.finishing || stateLayer.hovered
            stateColor: root.contentColor
            stateAlpha: stateLayer.stateAlpha
            seed: root.paperSeed
            z: -1
        }

        Behavior on color {
            enabled: CcMetrics.animationsEnabled
            ColorAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }

        StateLayer {
            id: stateLayer

            paperMode: root.paperActive
            enabled: root.acceptsInput
            disabled: !root.acceptsInput
            stateColor: root.isPower ? Theme.error : root.contentColor
            cornerRadius: root.bodyRadius
            tooltipText: root.tooltips ? [root.title, root.subtitle].filter(text => text !== "").join(" · ") : ""
            onClicked: root.activate()
            onWheel: wheelEvent => {
                wheelEvent.accepted = false;
                root.wheel(wheelEvent);
            }
        }

        FocusRing {
            radius: root.bodyRadius + Theme.focusRingOffset
            visible: root.activeFocus
        }

        Row {
            anchors.centerIn: parent
            spacing: Theme.spacingS
            visible: root.showLabel

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.iconName
                size: CcMetrics.iconBoxIconSize
                color: root.contentColor
                filled: root.finishing || (root.isPower && stateLayer.hovered)
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.finishing ? I18n.tr("Finish") : root.title
                font.pixelSize: CcMetrics.isTahoe ? DesignSystem.fontSizeBody : Theme.fontSizeMedium
                font.weight: CcMetrics.controlFontWeight
                color: root.contentColor
                elide: Text.ElideRight
                maximumLineCount: 1
                Accessible.ignored: true
            }
        }

        DIcon {
            anchors.centerIn: parent
            name: root.iconName
            size: CcMetrics.isTahoe ? Math.max(Theme.iconSizeSmall, CcMetrics.iconBoxIconSize - 1) : CcMetrics.iconBoxIconSize
            color: root.contentColor
            filled: root.finishing || (root.isPower && stateLayer.hovered)
            visible: !root.showLabel
        }
    }
}

import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.Modules.DDash
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets
import "../utils/widgets.js" as WidgetUtils

Item {
    id: root

    property var widgetData: ({})
    property var widgetDef: null
    property var host: null
    property bool live: true
    property bool interactive: true
    property real columns: 2
    property real rows: 2
    property bool compact: false

    signal optionChanged(string key, var value)

    readonly property bool wide: width >= height * 2
    readonly property bool background: widgetData?.background === true
    readonly property bool tall: height >= CcMetrics.gridRowUnit * 2
    readonly property real inset: background ? (tall ? CcMetrics.tallTilePadding : CcMetrics.tilePadding) : (wide ? Theme.spacingXS : 0)
    readonly property real innerHeight: Math.max(0, height - inset * 2)
    readonly property real innerWidth: Math.max(0, width - inset * 2)
    readonly property string shape: widgetData?.shape ?? WidgetUtils.USER_SHAPES[0]
    readonly property bool editMode: host?.editMode ?? false
    readonly property bool tapToClose: interactive && (host?.tapToClose ?? false)
    readonly property Item passthrough: shapeButton

    readonly property var resolvedOptions: DashRegistry.resolvedOptions("user", widgetData)
    readonly property bool showHostname: resolvedOptions.hostname !== false && UserInfoService.hostname !== ""
    readonly property bool showCompositor: resolvedOptions.compositor !== false && compositorName !== ""
    readonly property bool showUptime: resolvedOptions.uptime !== false
    readonly property bool showBadge: resolvedOptions.badge !== false
    readonly property string compositorName: CompositorService.displayName
    readonly property string displayName: UserInfoService.fullName || UserInfoService.username
    readonly property string primaryLabel: !tall && showHostname && !CcMetrics.isTahoe && !CcMetrics.isMaterial ? UserInfoService.username + " @ " + UserInfoService.hostname : UserInfoService.username
    readonly property string uptimeText: {
        const prefix = I18n.tr("up", "uptime prefix, e.g. 'up 4h 2m'");
        return DgopService.shortUptime ? prefix + DgopService.shortUptime.slice(2) : "";
    }
    readonly property string compactMeta: {
        const parts = [];
        if ((tall || CcMetrics.isTahoe || CcMetrics.isMaterial) && showHostname)
            parts.push(UserInfoService.hostname);
        if (showCompositor)
            parts.push(compositorName);
        if (showUptime && uptimeText !== "")
            parts.push(uptimeText);
        return parts.join(" · ");
    }
    readonly property bool showMaterialPills: wide && CcMetrics.isMaterial && !tall && width >= CcMetrics.columnWidth * 3.5 && (showCompositor || (showUptime && uptimeText !== ""))

    // Compact header avatars avoid dominating the row while keeping portrait tiles proportional.
    readonly property real wideAvatarCap: {
        if (tall)
            return Theme.buttonHeightS + Theme.spacingM;
        if (CcMetrics.isTahoe)
            return Theme.buttonHeightXS + Theme.spacingXS;
        if (CcMetrics.isAdwaita)
            return Theme.buttonHeightS - Theme.spacingXXS;
        if (CcMetrics.isPaper)
            return Theme.buttonHeightS - Theme.spacingXXS;
        return Theme.iconButtonSize;
    }
    readonly property real avatarSide: {
        if (wide)
            return Math.max(0, Math.min(innerHeight, wideAvatarCap));
        return Math.max(0, Math.min(innerWidth, innerHeight));
    }
    readonly property real bodyRadius: {
        if (!background)
            return CcMetrics.isMaterial ? Math.min(Theme.cornerRadiusL, height / 2) : CcMetrics.isTahoe ? Math.min(DesignSystem.cardRadius, height / 2) : Theme.fullRadius(avatarSide, avatarSide);
        return CcMetrics.tileRadiusFor(width, height, tall);
    }
    readonly property color badgeBg: CcMetrics.isMaterial ? Theme.primaryContainer : CcMetrics.iconBoxActiveColor
    readonly property color badgeFg: CcMetrics.isMaterial ? Theme.onPrimaryContainer : CcMetrics.iconBoxActiveContent
    readonly property color ringTint: CcMetrics.isTahoe ? Theme.macGlassBorderColor : (CcMetrics.isPaper ? DesignSystem.borderStrong : (CcMetrics.isAdwaita ? DesignSystem.borderColor : Theme.avatarRingColor))
    readonly property color primaryTextColor: CcMetrics.tileInactiveContent
    readonly property color mutedTextColor: CcMetrics.tileInactiveSubtitle
    readonly property string avatarSource: PortalService.profileImageUrl
    readonly property bool hasImage: avatarControl.hasImage
    readonly property bool showTrailingChevron: wide && CcMetrics.isTahoe && interactive && !tapToClose && width >= CcMetrics.columnWidth * 3
    readonly property bool showShapeButton: editMode && (!wide || (wide && CcMetrics.isMaterial))
    readonly property bool fullRowAccountsButton: wide && !tapToClose

    width: parent?.width ?? 0
    height: parent?.height ?? 0
    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true
    Accessible.role: Accessible.StaticText
    Accessible.name: [displayName, showHostname ? UserInfoService.hostname : "", showCompositor ? compositorName : "", showUptime ? uptimeText : ""].filter(s => s !== "").join(", ")

    Ref {
        service: DgopService
        modules: ["system"]
        active: root.live && root.wide && root.showUptime
    }

    PaperCutout {
        anchors.fill: parent
        visible: root.background && CcMetrics.isPaper
        fillColor: CcMetrics.tileInactiveColor
        outlined: true
        seed: 5
        z: -1
    }

    Rectangle {
        anchors.fill: parent
        radius: root.bodyRadius
        color: CcMetrics.tileInactiveColor
        border.width: CcMetrics.surfaceBorderWidth
        border.color: CcMetrics.tileInactiveBorderColor
        visible: root.background && !CcMetrics.isPaper

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: parent.radius * 0.5
            anchors.rightMargin: parent.radius * 0.5
            height: 1
            color: Theme.withAlpha("#ffffff", CcMetrics.isLight ? 0.35 : 0.14)
            visible: CcMetrics.isTahoe
        }
    }

    // Subtle notebook rule beneath unboxed Paper profile headers.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: DesignSystem.borderColor
        visible: root.wide && CcMetrics.isPaper && !root.background
    }

    Item {
        id: profileRow

        anchors.fill: parent
        anchors.margins: root.inset
        visible: root.wide

        CcUserAvatar {
            id: avatarControl

            x: I18n.isRtl ? parent.width - width : 0
            anchors.verticalCenter: parent.verticalCenter
            width: root.avatarSide
            height: root.avatarSide
            shape: root.shape
            useShapeMask: CcMetrics.isMaterial
            showBadge: root.showBadge
            loadImage: root.visible && root.wide
            badgeBg: root.badgeBg
            badgeFg: root.badgeFg
            ringTint: root.ringTint
            seed: 5
        }

        Column {
            anchors.left: avatarControl.right
            anchors.leftMargin: CcMetrics.isTahoe ? Theme.spacingS + Theme.spacingXXS : Theme.spacingM
            anchors.right: trailingChevron.visible ? trailingChevron.left : parent.right
            anchors.rightMargin: trailingChevron.visible ? Theme.spacingXS : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.tall ? Theme.spacingXS : (CcMetrics.isMaterial ? Theme.spacingXXS : 0)

            StyledText {
                width: parent.width
                text: root.primaryLabel
                font.pixelSize: root.tall ? Theme.fontSizeXLarge : (CcMetrics.isTahoe ? DesignSystem.fontSizeBody + 1 : Theme.fontSizeMedium)
                font.weight: CcMetrics.isTahoe ? DesignSystem.controlFontWeight : (CcMetrics.isAdwaita || CcMetrics.isPaper ? Font.Bold : Theme.fontWeightMedium)
                color: root.primaryTextColor
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
                maximumLineCount: 1
                Accessible.ignored: true
            }

            StyledText {
                width: parent.width
                visible: !root.showMaterialPills && text !== ""
                text: root.compactMeta
                font.pixelSize: CcMetrics.isTahoe ? DesignSystem.fontSizeSmall : Theme.fontSizeSmall
                color: root.mutedTextColor
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
                maximumLineCount: 1
                Accessible.ignored: true
            }

            Row {
                width: parent.width
                spacing: Theme.spacingXS
                visible: root.showMaterialPills

                Rectangle {
                    id: compositorPill

                    visible: root.showCompositor
                    height: compositorChipText.implicitHeight + Theme.spacingXXS * 2
                    width: Math.min(parent.width * 0.55, compositorChipText.implicitWidth + Theme.spacingS * 2)
                    radius: Theme.fullRadius(width, height)
                    color: Theme.secondaryContainer

                    StyledText {
                        id: compositorChipText

                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - Theme.spacingS * 2)
                        text: root.compositorName
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Theme.fontWeightMedium
                        color: Theme.onSecondaryContainer
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        Accessible.ignored: true
                    }
                }

                Rectangle {
                    readonly property real availableWidth: Math.max(0, parent.width - (compositorPill.visible ? compositorPill.width + parent.spacing : 0))

                    visible: root.showUptime && root.uptimeText !== "" && availableWidth >= Theme.spacingXL
                    height: uptimeChipText.implicitHeight + Theme.spacingXXS * 2
                    width: Math.min(availableWidth, uptimeChipText.implicitWidth + Theme.spacingS * 2)
                    radius: Theme.fullRadius(width, height)
                    color: Theme.chipSurface

                    StyledText {
                        id: uptimeChipText

                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - Theme.spacingS * 2)
                        text: root.uptimeText
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: root.mutedTextColor
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        Accessible.ignored: true
                    }
                }
            }
        }

        DIcon {
            id: trailingChevron

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            name: I18n.isRtl ? "chevron_left" : "chevron_right"
            size: Theme.iconSizeSmall
            color: root.mutedTextColor
            opacity: accountsButton.hovered ? 0.9 : 0.45
            visible: root.showTrailingChevron
        }
    }

    CcUserAvatar {
        id: compactAvatar

        anchors.centerIn: parent
        width: root.avatarSide
        height: root.avatarSide
        shape: root.shape
        useShapeMask: true
        showBadge: false
        loadImage: root.visible && !root.wide
        badgeBg: root.badgeBg
        badgeFg: root.badgeFg
        ringTint: root.ringTint
        seed: 7
        visible: !root.wide
    }

    StyledButton {
        objectName: "userCloseButton"
        anchors.fill: parent
        visible: root.tapToClose
        radius: root.bodyRadius
        Accessible.name: I18n.tr("Close")
        onClicked: root.host?.closeRequested()

        FocusRing {
            visible: parent.visualFocus
        }

        StateLayer {
            control: parent
            cornerRadius: root.bodyRadius
        }
    }

    StyledButton {
        id: accountsButton

        objectName: "userAvatarButton"
        x: {
            if (root.fullRowAccountsButton)
                return 0;
            if (!root.wide)
                return (root.width - width) / 2;
            return I18n.isRtl ? root.width - root.inset - width : root.inset;
        }
        y: root.fullRowAccountsButton ? 0 : (root.height - height) / 2
        width: root.fullRowAccountsButton ? root.width : Math.min(root.width, Math.max(root.avatarSide, root.wide ? Theme.minimumTouchTargetSize : root.avatarSide))
        height: root.fullRowAccountsButton ? root.height : Math.min(root.height, Math.max(root.avatarSide, root.wide ? Theme.minimumTouchTargetSize : root.avatarSide))
        radius: root.fullRowAccountsButton ? root.bodyRadius : Theme.fullRadius(width, height)
        visible: root.interactive
        Accessible.name: I18n.tr("Users & accounts", "settings sidebar category")
        onClicked: root.host?.accountsRequested()

        FocusRing {
            visible: parent.visualFocus
        }

        StateLayer {
            control: parent
            cornerRadius: parent.radius
            tooltipText: parent.Accessible.name
        }
    }

    DActionButton {
        id: shapeButton

        readonly property real avatarX: {
            if (!root.wide)
                return (root.width - root.avatarSide) / 2;
            return I18n.isRtl ? root.width - root.inset - root.avatarSide : root.inset;
        }
        readonly property real avatarY: (root.height - root.avatarSide) / 2

        x: I18n.isRtl ? avatarX + root.avatarSide - width : avatarX
        y: avatarY + root.avatarSide - height
        buttonSize: root.wide ? Math.max(Theme.iconSizeSmall + Theme.spacingXS, CcMetrics.shapeButtonSize - 4) : CcMetrics.shapeButtonSize
        iconSize: Theme.iconSizeSmall - (root.wide ? 2 : 0)
        iconName: "shuffle"
        iconColor: CcMetrics.tileInactiveContent
        backgroundColor: CcMetrics.iconBoxInactiveColor
        border.width: CcMetrics.isPaper ? 0 : CcMetrics.surfaceBorderWidth
        border.color: CcMetrics.iconBoxInactiveBorderColor
        Accessible.name: I18n.tr("Shuffle")
        visible: root.showShapeButton
        onClicked: root.optionChanged("shape", WidgetUtils.nextUserShape(root.shape))
    }
}

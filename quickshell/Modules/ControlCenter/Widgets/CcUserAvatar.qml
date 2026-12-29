import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Common
import qs.Modules.ControlCenter
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets
import "../../../Common/IconFolders.js" as IconFolders
import "../../../DCommon/Widgets/MaterialShapes.js" as Shapes

Item {
    id: root

    property string shape: "circle"
    property bool useShapeMask: CcMetrics.isMaterial
    property bool showBadge: false
    property bool loadImage: true
    property color badgeBg: CcMetrics.isMaterial ? Theme.primaryContainer : CcMetrics.iconBoxActiveColor
    property color badgeFg: CcMetrics.isMaterial ? Theme.onPrimaryContainer : CcMetrics.iconBoxActiveContent
    property color ringTint: CcMetrics.isTahoe ? Theme.macGlassBorderColor : (CcMetrics.isPaper ? DesignSystem.borderStrong : (CcMetrics.isAdwaita ? DesignSystem.borderColor : Theme.avatarRingColor))
    property real ringWidth: CcMetrics.isTahoe || CcMetrics.isAdwaita ? 1 : (CcMetrics.isPaper ? DesignSystem.borderWidth : Theme.avatarRingWidth)
    property real seed: 11

    readonly property string avatarSource: PortalService.profileImageUrl
    readonly property bool hasImage: picture.status === Image.Ready
    readonly property real side: Math.min(width, height)
    readonly property bool usePaperFrame: CcMetrics.isPaper && !useShapeMask
    readonly property real badgeSide: Math.round(Math.max(Theme.iconSizeSmall - Theme.spacingXXS, Math.min(Theme.iconSizeSmall + Theme.spacingXS, side * 0.38)))
    readonly property real badgeOverhang: CcMetrics.isTahoe || CcMetrics.isAdwaita ? 0.08 : 0.14
    readonly property real fallbackGlyphSize: Math.round(side * (CcMetrics.isTahoe ? 0.48 : 0.50))
    readonly property string maskShape: useShapeMask ? shape : "circle"
    // Names outside the Material catalog are dux-icons tile outlines.
    readonly property string outline: maskShape in Shapes.catalog ? "" : IconFolders.outlinePath(maskShape)
    readonly property real shapeFit: outline !== "" ? IconFolders.circleFit(maskShape) : Math.min(1, Shapes.rotationScale(maskShape))

    component AvatarShape: Shape {
        id: avatarShape

        property color color: Theme.primary

        anchors.centerIn: parent
        width: Math.round(parent.width * root.shapeFit)
        height: width
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            // Both path sources share the 64-unit outline canvas.
            scale: Qt.size(avatarShape.width / 64, avatarShape.height / 64)
            fillColor: avatarShape.color
            strokeColor: "transparent"
            strokeWidth: -1

            PathSvg {
                path: root.outline !== "" ? root.outline : Shapes.buildPath(root.maskShape, 64, 64, false)
            }
        }
    }

    PaperCutout {
        anchors.fill: parent
        visible: root.usePaperFrame && !root.hasImage
        circular: true
        fillColor: root.badgeBg
        outlined: true
        seed: root.seed
    }

    AvatarShape {
        color: root.badgeBg
        visible: !root.hasImage && !root.usePaperFrame
    }

    DIcon {
        anchors.centerIn: parent
        name: "person"
        size: root.fallbackGlyphSize
        color: root.badgeFg
        filled: true
        visible: !root.hasImage
    }

    Item {
        id: avatarMask

        anchors.fill: parent
        layer.enabled: root.hasImage
        visible: false

        AvatarShape {}
    }

    Image {
        id: picture

        anchors.fill: parent
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        smooth: true
        mipmap: true
        retainWhileLoading: true
        visible: root.hasImage
        sourceSize.width: Math.max(1, Math.ceil(width * Screen.devicePixelRatio))
        sourceSize.height: Math.max(1, Math.ceil(height * Screen.devicePixelRatio))
        source: root.loadImage ? root.avatarSource : ""
        layer.enabled: root.hasImage
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: avatarMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.fullRadius(width, height)
        color: "transparent"
        border.width: root.ringWidth
        border.color: root.ringTint
        visible: !root.useShapeMask && !root.usePaperFrame && root.ringWidth > 0
    }

    PaperCutout {
        anchors.fill: parent
        visible: root.usePaperFrame && root.hasImage
        circular: true
        fillColor: "transparent"
        outlined: true
        seed: root.seed
    }

    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -root.badgeSide * root.badgeOverhang
        anchors.bottomMargin: -root.badgeSide * root.badgeOverhang
        width: root.badgeSide
        height: root.badgeSide
        radius: CcMetrics.isPaper ? Math.min(DesignSystem.badgeRadius, width / 2) : Theme.fullRadius(width, height)
        color: CcMetrics.isTahoe ? (CcMetrics.isLight ? Theme.surfaceContainerLowest : Theme.surfaceContainerHigh) : root.badgeBg
        border.width: CcMetrics.isPaper ? 1 : (CcMetrics.isMaterial ? 0 : 1)
        border.color: root.ringTint
        visible: root.showBadge && root.side >= Theme.iconSizeLarge

        SystemLogo {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.62)
            height: width
            colorOverride: String(CcMetrics.isTahoe ? Theme.macGlassTextColor : root.badgeFg)
        }
    }
}

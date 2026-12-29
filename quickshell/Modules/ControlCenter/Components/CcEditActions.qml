import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.Modules.ControlCenter
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets

// Edit-mode actions hung off the panel; a removable drag turns the strip into the trash.
Item {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    property bool editMode: false
    property bool dragging: false
    property bool dragRemovable: false
    property bool canUndo: false
    property bool fixedHeight: false
    property var transientSurfaceTracker: null
    readonly property bool trashShown: editMode && dragging && dragRemovable
    property bool overTrash: false
    property color backgroundColor: CcMetrics.dialogColor
    property vector4d cornerRadii: Qt.vector4d(Theme.windowRadius, Theme.windowRadius, Theme.windowRadius, Theme.windowRadius)
    property bool joined: false
    property bool above: false
    readonly property real leftRadius: above ? cornerRadii.x : cornerRadii.w
    readonly property real rightRadius: above ? cornerRadii.y : cornerRadii.z
    readonly property color trashColor: overTrash ? Theme.errorContainer : Theme.withAlpha(Theme.error, Theme.stateLayerDrag)
    readonly property int actionHeight: CcMetrics.isTahoe || CcMetrics.isAdwaita ? Theme.buttonHeightXS + Theme.spacingXXS : Theme.iconButtonSize
    readonly property bool wideBar: width >= CcMetrics.columnWidth * 6
    readonly property bool showFinishLabel: wideBar && CcMetrics.isAdwaita
    readonly property color seamColor: {
        if (CcMetrics.isTahoe)
            return Theme.macGlassBorderColor;
        if (CcMetrics.isPaper)
            return DesignSystem.borderStrong;
        return DesignSystem.borderColor;
    }
    readonly property real seamY: above ? height - 1 : 0
    // `above` flips y, which also reverses every arc's sweep.
    readonly property string outline: {
        const w = width;
        const h = height;
        const lf = Math.min(leftRadius, w / 2, h / 2);
        const rf = Math.min(rightRadius, w / 2, h / 2);
        const y = v => above ? h - v : v;
        const s = flag => above ? 1 - flag : flag;
        const joinedEdge = joined ? `M 0 ${y(0)} L ${w} ${y(0)}` : `M 0 ${y(lf)} A ${lf} ${lf} 0 0 ${s(1)} ${lf} ${y(0)} L ${w - rf} ${y(0)} A ${rf} ${rf} 0 0 ${s(1)} ${w} ${y(rf)}`;
        return `${joinedEdge} L ${w} ${y(h - rf)} A ${rf} ${rf} 0 0 ${s(1)} ${w - rf} ${y(h)} L ${lf} ${y(h)} A ${lf} ${lf} 0 0 ${s(1)} 0 ${y(h - lf)} Z`;
    }

    signal addWidgetRequested
    signal undoRequested
    signal resetRequested
    signal clearRequested
    signal heightModeRequested(bool fixed)
    signal finishRequested
    signal cancelRequested

    implicitHeight: CcMetrics.editActionsHeight
    visible: editMode

    function actionsY(rowHeight) {
        if (!joined)
            return (height - rowHeight) / 2;
        return above ? height - rowHeight : 0;
    }

    // No far or side edge, so a held tile stays held until it moves back into the panel.
    function trashContains(scenePosition) {
        if (!trashShown)
            return false;
        const y = mapFromItem(null, scenePosition.x, scenePosition.y).y;
        return above ? y <= height + CcMetrics.sheetPadding : y >= -CcMetrics.sheetPadding;
    }

    Loader {
        anchors.fill: parent
        active: root.editMode

        sourceComponent: Item {
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: root.joined ? -1 : CcMetrics.surfaceBorderWidth
                    strokeColor: root.joined ? "transparent" : CcMetrics.surfaceBorderColor
                    fillColor: root.backgroundColor
                    PathSvg {
                        path: root.outline
                    }
                }
            }

            // Crisp style-native joined separator (flat hairline for Adwaita/Tahoe, dashed ink rule for Paper).
            Shape {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: CcMetrics.sheetPadding
                anchors.rightMargin: CcMetrics.sheetPadding
                y: root.seamY
                height: 1
                visible: root.joined && !root.trashShown && !CcMetrics.isMaterial
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: root.seamColor
                    strokeWidth: CcMetrics.isPaper ? 1.2 : 1
                    strokeStyle: CcMetrics.isPaper ? ShapePath.DashLine : ShapePath.SolidLine
                    dashPattern: [5, 4]
                    fillColor: "transparent"
                    startX: 0
                    startY: 0.5
                    PathLine {
                        x: Math.max(0, root.width - CcMetrics.sheetPadding * 2)
                        y: 0.5
                    }
                }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                opacity: root.trashShown ? 1 : 0
                visible: opacity > 0

                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0
                        y1: 0
                        x2: 0
                        y2: root.height
                        GradientStop {
                            position: 0
                            color: root.above ? root.trashColor : "transparent"
                        }
                        GradientStop {
                            position: 1
                            color: root.above ? "transparent" : root.trashColor
                        }
                    }
                    PathSvg {
                        path: root.outline
                    }
                }

                Behavior on opacity {
                    enabled: CcMetrics.animationsEnabled
                    NumberAnimation {
                        duration: Theme.expressiveDurations.expressiveFastEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveFastEffects
                    }
                }
            }

            Row {
                id: startRow

                anchors.left: parent.left
                anchors.leftMargin: CcMetrics.sheetPadding
                y: root.actionsY(height)
                spacing: CcMetrics.isAdwaita ? Theme.spacingXS : Theme.spacingS
                visible: !root.trashShown

                DButton {
                    buttonHeight: root.actionHeight
                    iconName: "add"
                    text: I18n.tr("Add widget")
                    variant: CcMetrics.isPaper ? "outlined" : "tonal"
                    maximumWidth: Math.max(Theme.iconButtonSize, root.width - endRow.width - moreButton.width - CcMetrics.sheetPadding * 2 - startRow.spacing - Theme.spacingS * 2)
                    onClicked: root.addWidgetRequested()
                }

                CcEditMenuButton {
                    id: moreButton

                    buttonSize: root.actionHeight
                    canUndo: root.canUndo
                    fixedHeight: root.fixedHeight
                    transientSurfaceTracker: root.transientSurfaceTracker
                    onUndoRequested: root.undoRequested()
                    onResetRequested: root.resetRequested()
                    onClearRequested: root.clearRequested()
                    onHeightModeRequested: fixed => root.heightModeRequested(fixed)
                }
            }

            Row {
                id: endRow

                anchors.right: parent.right
                anchors.rightMargin: CcMetrics.sheetPadding
                y: root.actionsY(height)
                spacing: Theme.spacingS
                visible: !root.trashShown

                DActionButton {
                    buttonSize: root.actionHeight
                    circular: !CcMetrics.isAdwaita && !CcMetrics.isPaper
                    iconName: "close"
                    iconSize: CcMetrics.isTahoe ? Math.max(Theme.iconSizeSmall, CcMetrics.iconBoxIconSize - 1) : CcMetrics.iconBoxIconSize
                    iconColor: CcMetrics.tileInactiveContent
                    backgroundColor: CcMetrics.isMaterial ? Theme.hostChipSurface : (CcMetrics.isTahoe ? "transparent" : (CcMetrics.isPaper ? "transparent" : CcMetrics.iconBoxInactiveColor))
                    border.width: CcMetrics.isMaterial ? 0 : (CcMetrics.isPaper ? DesignSystem.borderWidth : (CcMetrics.isTahoe ? 1 : CcMetrics.surfaceBorderWidth))
                    border.color: CcMetrics.isTahoe ? Theme.macGlassBorderColor : (CcMetrics.isPaper ? DesignSystem.borderStrong : CcMetrics.iconBoxInactiveBorderColor)
                    tooltipText: I18n.tr("Discard")
                    onClicked: root.cancelRequested()
                }

                DButton {
                    visible: root.showFinishLabel
                    buttonHeight: root.actionHeight
                    iconName: "check"
                    text: I18n.tr("Finish")
                    variant: "filled"
                    onClicked: root.finishRequested()
                }

                DActionButton {
                    visible: !root.showFinishLabel
                    buttonSize: root.actionHeight
                    circular: !CcMetrics.isPaper
                    iconName: "check"
                    iconSize: CcMetrics.isTahoe ? Math.max(Theme.iconSizeSmall, CcMetrics.iconBoxIconSize - 1) : CcMetrics.iconBoxIconSize
                    iconColor: CcMetrics.isTahoe && CcMetrics.tahoeSemantic ? Theme.primary : Theme.onPrimary
                    backgroundColor: CcMetrics.isTahoe && CcMetrics.tahoeSemantic ? CcMetrics.iconBoxActiveColor : Theme.primary
                    border.width: CcMetrics.isTahoe && CcMetrics.tahoeSemantic ? 1 : (CcMetrics.isPaper ? DesignSystem.borderWidth : 0)
                    border.color: CcMetrics.isPaper ? DesignSystem.borderStrong : CcMetrics.iconBoxActiveBorderColor
                    tooltipText: I18n.tr("Finish")
                    onClicked: root.finishRequested()
                }
            }

            Rectangle {
                id: trashBadge

                anchors.horizontalCenter: parent.horizontalCenter
                y: root.actionsY(height)
                width: trashRow.implicitWidth + Theme.spacingM * 2
                height: root.actionHeight
                radius: CcMetrics.isPaper ? Math.min(DesignSystem.controlRadius, height / 2) : Theme.fullRadius(width, height)
                color: CcMetrics.isPaper ? "transparent" : (root.overTrash ? Theme.error : Theme.withAlpha(Theme.errorContainer, 0.92))
                border.width: !CcMetrics.isPaper && CcMetrics.isTahoe ? 1 : 0
                border.color: Theme.withAlpha(Theme.error, 0.40)
                scale: root.overTrash ? 1.04 : 1.0
                visible: root.trashShown

                PaperCutout {
                    anchors.fill: parent
                    visible: CcMetrics.isPaper
                    fillColor: root.overTrash ? Theme.error : Theme.errorContainer
                    outlined: true
                    seed: 23
                    z: -1
                }

                Behavior on scale {
                    enabled: CcMetrics.animationsEnabled
                    NumberAnimation {
                        duration: Theme.shortDuration
                        easing.type: Theme.standardEasing
                    }
                }

                Row {
                    id: trashRow

                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "delete"
                        size: CcMetrics.iconBoxIconSize
                        filled: root.overTrash
                        color: root.overTrash ? Theme.onError : Theme.onErrorContainer
                        Accessible.role: Accessible.Graphic
                        Accessible.name: I18n.tr("Remove")
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Remove")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: CcMetrics.controlFontWeight
                        color: root.overTrash ? Theme.onError : Theme.onErrorContainer
                        Accessible.ignored: true
                    }
                }
            }
        }
    }
}

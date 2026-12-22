pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modals.DLauncherV2.Components

Item {
    id: root

    property string currentSource: "all"
    property var sourceOptions: []
    property bool open: false
    property Item dismissParent: null
    property Item focusReturnTarget: null

    signal sourceSelected(string sourceId)

    readonly property bool filtered: currentSource !== "all"
    readonly property bool glass: Theme.blurLayersActive

    readonly property var activeOption: {
        for (let i = 0; i < sourceOptions.length; i++) {
            if (sourceOptions[i].id === currentSource)
                return sourceOptions[i];
        }
        return {
            "id": "all",
            "label": I18n.tr("All"),
            "shortLabel": I18n.tr("Source"),
            "count": 0
        };
    }

    readonly property string triggerLabel: filtered
        ? (activeOption.shortLabel || activeOption.label)
        : I18n.tr("Source")

    function toggle() {
        open = !open;
    }

    function close() {
        if (open)
            open = false;
    }

    implicitHeight: LauncherMetrics.searchHeight
    height: implicitHeight
    implicitWidth: Math.min(220, Math.max(108, triggerRow.implicitWidth + Theme.spacingM * 2 + (filtered ? clearBtn.width + Theme.spacingXS : 0)))
    width: implicitWidth

    Rectangle {
        id: triggerPill
        anchors.fill: parent
        radius: DesignSystem.pillControls ? Theme.fullRadius(width, height) : DesignSystem.controlRadiusFor(height, false)
        color: {
            if (root.filtered) {
                return root.glass
                    ? Theme.withAlpha(Theme.primaryContainer, triggerArea.containsMouse ? 0.85 : 0.72)
                    : Theme.primaryContainer;
            }
            if (root.open || triggerArea.containsMouse) {
                return root.glass
                    ? Theme.withAlpha(DesignSystem.material ? Theme.surfaceContainerHigh : DesignSystem.popupBg, 0.72)
                    : (DesignSystem.material ? Theme.surfaceContainerHigh : DesignSystem.controlFillHover);
            }
            return DesignSystem.material ? Theme.chipSurface : DesignSystem.controlFill;
        }
        border.width: DesignSystem.material ? Theme.outlineWidth : DesignSystem.borderWidth
        border.color: (root.filtered || root.open) ? DesignSystem.accentColor : (DesignSystem.material ? Theme.outlineVariant : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor))

        Behavior on color {
            ColorAnimation {
                duration: Theme.shorterDuration
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Theme.shorterDuration
            }
        }

        MouseArea {
            id: triggerArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggle()
        }

        Row {
            id: triggerRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            Item {
                width: Theme.iconSizeSmall
                height: Theme.iconSizeSmall
                anchors.verticalCenter: parent.verticalCenter

                SourceBadge {
                    anchors.centerIn: parent
                    source: root.currentSource
                    glyphSize: Theme.iconSizeSmall
                    showRepoBadge: true
                    badgeVisible: root.filtered
                }

                DIcon {
                    anchors.centerIn: parent
                    visible: !root.filtered
                    name: "filter_list"
                    size: Theme.iconSizeSmall
                    color: Theme.onSurfaceVariant
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.triggerLabel
                font.pixelSize: Theme.fontSizeMedium
                font.weight: root.filtered ? Theme.fontWeightMedium : Font.Normal
                color: root.filtered ? Theme.onPrimaryContainer : Theme.onSurface
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "expand_more"
                size: Theme.iconSizeSmall
                color: root.filtered ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                rotation: root.open ? 180 : 0

                Behavior on rotation {
                    NumberAnimation {
                        duration: Theme.shorterDuration
                        easing.type: Theme.standardEasing
                    }
                }
            }
        }

        Item {
            id: clearBtn
            visible: root.filtered
            width: 22
            height: 22
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: clearArea.containsMouse ? Theme.withAlpha(Theme.onPrimaryContainer, 0.16) : "transparent"
            }

            DIcon {
                anchors.centerIn: parent
                name: "close"
                size: 14
                color: Theme.onPrimaryContainer
            }

            MouseArea {
                id: clearArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    mouse.accepted = true;
                    root.close();
                    root.sourceSelected("all");
                    if (root.focusReturnTarget)
                        root.focusReturnTarget.forceActiveFocus();
                }
            }
        }
    }

    // Full-area hover & click blocker placed right below searchRow (z: 50)
    // and above resultsContainer (z: 0) so hovering or clicking outside never
    // leaks through to app tiles underneath.
    MouseArea {
        id: outsideCatcher
        parent: root.dismissParent ? root.dismissParent : root.parent
        anchors.fill: parent
        visible: root.open
        enabled: root.open
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        z: 49
        onPressed: mouse => {
            root.close();
            if (root.focusReturnTarget)
                root.focusReturnTarget.forceActiveFocus();
            mouse.accepted = true;
        }
    }

    Rectangle {
        id: popupMenu
        visible: opacity > 0.01
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.96
        transformOrigin: Item.TopRight
        z: 201
        width: 236
        height: menuColumn.implicitHeight + Theme.spacingXS * 2
        x: root.width - width
        y: root.height + Theme.spacingXS
        radius: DesignSystem.material ? Theme.cornerRadiusL : DesignSystem.popupRadius
        color: {
            const base = DesignSystem.material ? Theme.surfaceContainer : DesignSystem.popupBg;
            return root.glass ? Theme.withAlpha(base, 0.92) : base;
        }
        border.width: DesignSystem.material ? Theme.outlineWidth : DesignSystem.borderWidth
        border.color: DesignSystem.material ? Theme.outlineMedium : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor)
        clip: true

        // Swallow hover/clicks in the 2px row gaps and popup margins
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.shorterDuration
                easing.type: Theme.standardEasing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.shorterDuration
                easing.type: Theme.standardEasing
            }
        }

        Column {
            id: menuColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingXS
            spacing: 2

            Repeater {
                model: root.sourceOptions

                delegate: Rectangle {
                    id: optionRow
                    required property var modelData
                    readonly property color selectedText: DesignSystem.material ? Theme.onPrimaryContainer : DesignSystem.textColor
                    readonly property bool selected: modelData.id === root.currentSource

                    width: menuColumn.width
                    height: 34
                    radius: DesignSystem.material ? Theme.cornerRadiusM : DesignSystem.navItemRadius
                    color: selected
                        ? (DesignSystem.material ? Theme.withAlpha(Theme.primaryContainer, root.glass ? 0.75 : 1.0) : DesignSystem.selectedFill)
                        : (rowArea.containsMouse ? (DesignSystem.material ? Theme.withAlpha(Theme.onSurface, 0.08) : DesignSystem.hoverFill) : "transparent")

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingS
                        anchors.right: countText.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS

                        Item {
                            width: Theme.iconSizeSmall
                            height: Theme.iconSizeSmall
                            anchors.verticalCenter: parent.verticalCenter

                            SourceBadge {
                                anchors.centerIn: parent
                                source: optionRow.modelData.id
                                glyphSize: Theme.iconSizeSmall
                                showRepoBadge: true
                                badgeVisible: optionRow.modelData.id !== "all"
                            }

                            DIcon {
                                anchors.centerIn: parent
                                visible: optionRow.modelData.id === "all"
                                name: "apps"
                                size: Theme.iconSizeSmall
                                color: optionRow.selected ? optionRow.selectedText : Theme.onSurfaceVariant
                            }
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: optionRow.modelData.label
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: optionRow.selected ? Theme.fontWeightMedium : Font.Normal
                            color: optionRow.selected ? optionRow.selectedText : Theme.onSurface
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    StyledText {
                        id: countText
                        anchors.right: checkIcon.visible ? checkIcon.left : parent.right
                        anchors.rightMargin: checkIcon.visible ? Theme.spacingXS : Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(optionRow.modelData.count ?? 0)
                        font.pixelSize: Theme.fontSizeSmall
                        color: optionRow.selected ? optionRow.selectedText : Theme.onSurfaceVariant
                        opacity: optionRow.selected ? 1 : 0.8
                    }

                    DIcon {
                        id: checkIcon
                        visible: optionRow.selected
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        name: "check"
                        size: 16
                        color: optionRow.selectedText
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.close();
                            root.sourceSelected(optionRow.modelData.id);
                            if (root.focusReturnTarget)
                                root.focusReturnTarget.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
}

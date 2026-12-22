pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import "ProcessColumns.js" as ProcessColumns

// Standalone style-aware Columns dialog preserving the CcSheetDialog API used by ProcessListModal.
Item {
    id: root

    property var columns: ProcessColumns.DEFAULT_COLUMNS
    property bool shown: false
    property Item backdrop: null
    property real panelWidth: ProcessListMetrics.dialogWidth

    signal columnsEdited(var columns)
    signal dismissed

    readonly property var entries: [["cpu"], ["memory"], ["gpu"], ["vram"], ["gpuVideo"], ["diskRead", "diskWrite"], ["connections", "netRx", "netTx"], ["status"], ["threads"], ["nice"], ["cpuTime"], ["pid"], ["user"]]

    function setEntry(ids, on) {
        const next = ProcessColumns.COLUMNS.map(c => c.id).filter(id => ids.includes(id) ? on : columns.includes(id));
        columnsEdited(next);
    }

    function present() {
        flick.contentY = 0;
        shown = true;
        focusScope.forceActiveFocus();
    }

    function dismiss() {
        if (!shown)
            return;
        shown = false;
        dismissed();
    }

    anchors.fill: parent
    visible: shown || panel.opacity > 0
    z: 900

    MouseArea {
        anchors.fill: parent
        enabled: root.shown
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.AllButtons
        onClicked: root.dismiss()
        onWheel: wheel => wheel.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha(Theme.backdropColor, SystemMonitorStyle.paper ? 0.35 : Theme.scrimAlpha)
        opacity: root.shown ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: 130 }
        }
    }

    FocusScope {
        id: focusScope
        anchors.fill: parent
        focus: root.shown
        enabled: root.shown

        Keys.onEscapePressed: event => {
            root.dismiss();
            event.accepted = true;
        }
    }

    Rectangle {
        id: panel
        parent: focusScope
        anchors.centerIn: parent
        width: Math.min(root.panelWidth, root.width - Theme.spacingL * 2)
        height: Math.min(root.height - Theme.spacingXL * 2, header.height + listWrap.implicitHeight + Theme.spacingL * 3)
        radius: SystemMonitorStyle.dialogRadius
        color: SystemMonitorStyle.dialogSurface
        border.width: SystemMonitorStyle.borderWidth
        border.color: SystemMonitorStyle.borderStrong
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.96

        Behavior on opacity {
            NumberAnimation { duration: 130 }
        }

        Behavior on scale {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        // Absorb clicks inside the dialog card so they don't hit the backdrop.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            RowLayout {
                id: header
                Layout.fillWidth: true
                spacing: Theme.spacingS

                DIcon {
                    name: "view_column"
                    size: Theme.iconSize
                    color: SystemMonitorStyle.adwaita ? SystemMonitorStyle.textPrimary : SystemMonitorStyle.accent
                }

                StyledText {
                    Layout.fillWidth: true
                    text: SystemMonitorStyle.paper ? I18n.tr("Columns").toUpperCase() : I18n.tr("Columns")
                    font.family: SystemMonitorStyle.dataFontFamily
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    color: SystemMonitorStyle.textPrimary
                }

                DActionButton {
                    buttonSize: 28
                    iconSize: 16
                    iconName: "close"
                    iconColor: SystemMonitorStyle.textSecondary
                    Accessible.name: I18n.tr("Close")
                    onClicked: root.dismiss()
                }
            }

            DFlickable {
                id: flick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: listWrap.implicitHeight
                clip: true

                SysmonGroup {
                    id: listWrap
                    width: flick.width
                    customPaddingV: 0
                    customPaddingH: SystemMonitorStyle.groupPadH

                    Repeater {
                        model: root.entries.length

                        Item {
                            id: colRow
                            required property int index
                            readonly property var ids: root.entries[index]
                            readonly property bool checked: root.columns.includes(ids[0])
                            readonly property string label: ids.length > 1
                                ? ProcessListMetrics.groupLabel(ProcessColumns.COLUMNS.find(c => c.id === ids[0]).group)
                                : ProcessListMetrics.columnLabel(ids[0])

                            height: SystemMonitorStyle.adwaita ? 40 : (SystemMonitorStyle.tahoe ? 34 : (SystemMonitorStyle.paper ? 36 : Theme.buttonHeightS))

                            RowLayout {
                                anchors.fill: parent
                                spacing: Theme.spacingM

                                StyledText {
                                    Layout.fillWidth: true
                                    text: colRow.label
                                    font.family: SystemMonitorStyle.dataFontFamily
                                    font.pixelSize: SystemMonitorStyle.tahoe ? 12 : Theme.fontSizeMedium
                                    color: SystemMonitorStyle.textPrimary
                                    elide: Text.ElideRight
                                }

                                // Checkbox/toggle badge styled per design language.
                                Rectangle {
                                    width: SystemMonitorStyle.paper ? 18 : 34
                                    height: 18
                                    radius: SystemMonitorStyle.paper ? 1 : height / 2
                                    color: colRow.checked
                                        ? (SystemMonitorStyle.paper ? SystemMonitorStyle.paperChartInk : SystemMonitorStyle.accent)
                                        : (SystemMonitorStyle.paper ? "transparent" : SystemMonitorStyle.controlFill)
                                    border.width: 1
                                    border.color: colRow.checked
                                        ? (SystemMonitorStyle.paper ? SystemMonitorStyle.paperChartInk : SystemMonitorStyle.accent)
                                        : SystemMonitorStyle.borderStrong

                                    DIcon {
                                        anchors.centerIn: parent
                                        visible: SystemMonitorStyle.paper && colRow.checked
                                        name: "check"
                                        size: 13
                                        color: SystemMonitorStyle.paperCard
                                    }

                                    Rectangle {
                                        visible: !SystemMonitorStyle.paper
                                        width: 12
                                        height: 12
                                        radius: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: colRow.checked ? parent.width - width - 3 : 3
                                        color: colRow.checked ? (SystemMonitorStyle.tahoe ? "#FFFFFF" : Theme.onPrimary) : SystemMonitorStyle.textSecondary

                                        Behavior on x {
                                            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setEntry(colRow.ids, !colRow.checked)
                            }
                        }
                    }
                }
            }
        }
    }
}

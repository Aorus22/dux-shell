pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets
import "Drives.js" as Drives

Item {
    id: root

    Rectangle {
        anchors.fill: parent
        visible: SystemMonitorStyle.tahoe || SystemMonitorStyle.paper || SystemMonitorStyle.adwaita
        anchors.margins: SystemMonitorStyle.pageInset
        radius: SystemMonitorStyle.tahoe ? SystemMonitorStyle.paneRadius : 0
        color: SystemMonitorStyle.contentBg
        border.width: SystemMonitorStyle.tahoe ? 1 : 0
        border.color: SystemMonitorStyle.borderColor
    }

    readonly property var drives: DriveService.drives ?? []
    readonly property bool hasDrives: drives.length > 0
    readonly property var mounts: DgopService.diskMounts ?? []
    // With drive data, only mounts outside every drive; without it (old core, no UDisks), all of them
    readonly property var looseMounts: hasDrives ? mounts.filter(m => !Drives.driveByMount(m.mount, drives)) : mounts

    function scrollToTop() {
        scroll.contentY = 0;
    }

    Ref {
        service: DgopService
        modules: ["diskmounts"]
        active: root.visible
    }

    // Held until the first drive reply, so the cards do not shuffle in one by one on the first visit.
    readonly property bool ready: DriveService.loaded || !DriveService.polling

    DSpinner {
        anchors.centerIn: parent
        size: Theme.iconSize * 2
        visible: !root.ready
    }

    DFlickable {
        id: scroll
        anchors.fill: parent
        anchors.margins: SystemMonitorStyle.pageInset
        clip: SystemMonitorStyle.tahoe
        fadeEdges: !SystemMonitorStyle.tahoe
        visible: root.ready
        contentWidth: width
        contentHeight: column.implicitHeight

        ColumnLayout {
            id: column
            x: SystemMonitorStyle.material ? 0 : SystemMonitorStyle.outerPad
            y: SystemMonitorStyle.material ? 0 : SystemMonitorStyle.outerPad
            width: scroll.width - (SystemMonitorStyle.material ? 0 : SystemMonitorStyle.outerPad * 2)
            spacing: SystemMonitorStyle.tahoe ? Theme.spacingXL : Theme.spacingL

            Repeater {
                model: root.drives.length

                DriveCard {
                    required property int index
                    Layout.fillWidth: true
                    expanded: index === 0
                    drive: root.drives[index]
                    mounts: root.mounts
                    onInstallRequested: DriveService.install()
                }
            }

            // Spacing 0 like SettingsCard: the label's own bottom gap sets the distance to the list.
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.looseMounts.length > 0
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    Layout.bottomMargin: Theme.spacingXS
                    text: SystemMonitorStyle.paper ? I18n.tr("Mount Points", "mount points header in system monitor").toUpperCase() : I18n.tr("Mount Points", "mount points header in system monitor")
                    font.family: SystemMonitorStyle.dataFontFamily
                    font.pixelSize: SystemMonitorStyle.adwaita || SystemMonitorStyle.paper ? Theme.fontSizeSmall + 1 : Theme.fontSizeMedium
                    font.weight: SystemMonitorStyle.adwaita || SystemMonitorStyle.paper ? Font.Bold : Font.Medium
                    color: SystemMonitorStyle.adwaita ? SystemMonitorStyle.textPrimary : SystemMonitorStyle.textSecondary
                }

                SysmonGroup {
                    Layout.fillWidth: true
                    flat: false
                    customPaddingV: 0
                    customPaddingH: SystemMonitorStyle.groupPadH

                    Repeater {
                        model: root.looseMounts.length

                        RowLayout {
                            id: mountRow

                            required property int index
                            readonly property var mount: root.looseMounts[index] ?? ({})
                            readonly property real usedRatio: (parseFloat(mount.percent) || 0) / 100

                            width: parent?.width ?? 0
                            height: SystemMonitorStyle.tahoe ? 34 : Theme.buttonHeightS
                            spacing: Theme.spacingL

                            DIcon {
                                name: "folder"
                                size: Theme.iconSizeSmall
                                color: SystemMonitorStyle.textSecondary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: mountRow.mount.mount ?? ""
                                font.family: SystemMonitorStyle.dataFontFamily
                                font.pixelSize: Theme.fontSizeMedium
                                color: SystemMonitorStyle.textPrimary
                                wrapMode: Text.NoWrap
                                elide: Text.ElideMiddle
                            }

                            StyledText {
                                Layout.preferredWidth: Theme.fontSizeMedium * 10
                                text: mountRow.mount.device ?? ""
                                font.family: SystemMonitorStyle.dataFontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: SystemMonitorStyle.textSecondary
                                wrapMode: Text.NoWrap
                                elide: Text.ElideMiddle
                            }

                            StyledText {
                                Layout.preferredWidth: Theme.fontSizeMedium * 7
                                text: mountRow.mount.fstype ?? ""
                                font.family: SystemMonitorStyle.dataFontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: SystemMonitorStyle.textSecondary
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.preferredWidth: Theme.fontSizeMedium * 10
                                Layout.preferredHeight: SystemMonitorStyle.tahoe ? 4 : Theme.spacingS
                                radius: SystemMonitorStyle.paper ? 0 : height / 2
                                color: SystemMonitorStyle.tahoe ? Theme.withAlpha(Theme.macGlassTextColor, SystemMonitorStyle.isLight ? 0.10 : 0.12) : SystemMonitorStyle.cardAltBg

                                Rectangle {
                                    width: parent.width * Math.min(1, mountRow.usedRatio)
                                    height: parent.height
                                    radius: parent.radius
                                    color: mountRow.usedRatio > 0.95 ? SystemMonitorStyle.danger : mountRow.usedRatio > 0.85 ? SystemMonitorStyle.warning : SystemMonitorStyle.accent
                                }
                            }

                            NumericText {
                                Layout.preferredWidth: Theme.fontSizeMedium * 12
                                horizontalAlignment: Text.AlignRight
                                text: (mountRow.mount.used ?? "") + " / " + (mountRow.mount.size ?? "")
                                font.family: SystemMonitorStyle.dataFontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: SystemMonitorStyle.textPrimary
                            }
                        }
                    }
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Theme.spacingXL
                visible: !root.hasDrives && root.mounts.length === 0
                text: I18n.tr("No mount points found", "empty state in disk mounts list")
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
            }
        }
    }
}

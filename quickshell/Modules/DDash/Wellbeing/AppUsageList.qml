pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modules.DDash
import qs.Widgets
import "Wellbeing.js" as Wellbeing

DCard {
    id: root

    property var day: null

    readonly property var apps: day ? Wellbeing.topApps([day], WellbeingMetrics.listedApps) : []
    readonly property real longest: apps.length > 0 ? apps[0].seconds : 0
    readonly property color meterColor: DesignSystem.tahoeSemantic ? "#0a84ff" : DesignSystem.accentColor
    readonly property color overColor: DesignSystem.tahoeSemantic ? "#ff453a" : Theme.error

    signal limitRequested(string appId)

    restRadius: DashMetrics.surfaceRadius
    color: DesignSystem.tahoe ? DashMetrics.panelCardColor : (DesignSystem.material || tinted ? surfaceColor : DesignSystem.cardBg)
    border.width: DashMetrics.cardBorderWidth
    border.color: DashMetrics.cardBorderColor
    pad: Theme.spacingL

    StyledText {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        text: I18n.tr("Most used apps", "screen time card title, apps ranked by time")
        font.pixelSize: DesignSystem.tahoe ? Math.max(10, Theme.fontSizeSmall - 1) : Theme.fontSizeLarge
        font.weight: DesignSystem.tahoe ? Font.DemiBold : Theme.fontWeightMedium
        font.letterSpacing: DesignSystem.tahoe ? 0.6 : 0
        font.capitalization: DesignSystem.tahoe ? Font.AllUppercase : Font.MixedCase
        color: DesignSystem.tahoe ? DesignSystem.textMuted : root.contentColor
        elide: Text.ElideRight
    }

    StyledText {
        anchors.centerIn: list
        width: list.width - Theme.spacingL * 2
        visible: root.apps.length === 0
        text: I18n.tr("Nothing tracked yet", "empty state of the screen time app list")
        font.pixelSize: Theme.fontSizeMedium
        color: root.mutedColor
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }

    DListView {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.topMargin: Theme.spacingM
        anchors.bottom: parent.bottom
        clip: true
        spacing: DesignSystem.tahoe ? 0 : DashMetrics.groupedListGap
        showScrollBar: false
        model: root.apps

        delegate: DListItem {
            id: row

            required property var modelData
            required property int index

            readonly property string appId: modelData.appId
            readonly property int limitMinutes: WellbeingService.appLimitMinutes(appId)
            readonly property bool overLimit: limitMinutes > 0 && modelData.seconds >= limitMinutes * 60

            width: ListView.view.width
            height: DesignSystem.tahoe ? 52 : WellbeingMetrics.appRowHeight
            surfaceColor: DesignSystem.tahoe ? "transparent" : root.chipColor
            firstInGroup: index === 0
            lastInGroup: index === root.apps.length - 1
            Accessible.name: WellbeingService.appName(appId)
            onClicked: root.limitRequested(appId)

            // Tahoe Screen Time row: icon | name + duration over a thin capsule bar | timer button
            Rectangle {
                visible: DesignSystem.tahoe && row.index < root.apps.length - 1
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS + tahoeIcon.width + Theme.spacingM
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingXS
                anchors.bottom: parent.bottom
                height: 1
                color: DesignSystem.dividerColor
            }

            Item {
                visible: DesignSystem.tahoe
                anchors.fill: parent
                anchors.leftMargin: Theme.spacingS
                anchors.rightMargin: Theme.spacingXS

                AppIcon {
                    id: tahoeIcon
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    appId: row.appId
                    iconSize: 28
                }

                Column {
                    anchors.left: tahoeIcon.right
                    anchors.leftMargin: Theme.spacingM
                    anchors.right: tahoeLimitButton.left
                    anchors.rightMargin: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Item {
                        width: parent.width
                        height: tahoeName.implicitHeight

                        StyledText {
                            id: tahoeName
                            anchors.left: parent.left
                            anchors.right: tahoeDuration.left
                            anchors.rightMargin: Theme.spacingS
                            text: WellbeingService.appName(row.appId)
                            font.pixelSize: Theme.fontSizeMedium - 1
                            font.weight: Font.Medium
                            color: DesignSystem.textColor
                            elide: Text.ElideRight
                        }

                        NumericText {
                            id: tahoeDuration
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: WellbeingService.formatDuration(row.modelData.seconds)
                            font.pixelSize: Theme.fontSizeSmall + 1
                            font.weight: Font.Medium
                            color: row.overLimit ? root.overColor : DesignSystem.textMuted
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Theme.macGlassControlFillStrong

                        Rectangle {
                            width: root.longest > 0 ? Math.max(4, parent.width * row.modelData.seconds / root.longest) : 0
                            height: parent.height
                            radius: 2
                            color: row.overLimit ? root.overColor : root.meterColor

                            Behavior on width {
                                enabled: DashMetrics.animationsEnabled
                                NumberAnimation {
                                    duration: DashMetrics.fadeDuration
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }

                DActionButton {
                    id: tahoeLimitButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: 26
                    iconName: row.limitMinutes > 0 ? "timer" : "timer_off"
                    iconColor: row.limitMinutes > 0 ? root.meterColor : DesignSystem.textMuted
                    tooltipText: row.limitMinutes > 0 ? I18n.tr("%1 min").arg(row.limitMinutes) : I18n.tr("Set limit", "button that opens the per-app screen time limit editor")
                    onClicked: root.limitRequested(row.appId)
                }
            }

            AppIcon {
                id: icon
                visible: !DesignSystem.tahoe
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                appId: row.appId
                iconSize: Theme.iconSizeLarge
            }

            StyledText {
                visible: !DesignSystem.tahoe
                anchors.left: icon.right
                anchors.leftMargin: Theme.spacingM
                anchors.right: duration.left
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                text: WellbeingService.appName(row.appId)
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: row.contentColor
                elide: Text.ElideRight
            }

            NumericText {
                id: duration
                visible: !DesignSystem.tahoe
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingL
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                text: WellbeingService.formatDuration(row.modelData.seconds)
                font.pixelSize: Theme.fontSizeMedium
                color: row.overLimit ? Theme.error : row.supportingContentColor
            }
        }
    }
}

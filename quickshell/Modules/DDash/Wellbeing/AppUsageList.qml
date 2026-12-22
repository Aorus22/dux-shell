pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modules.DDash
import qs.Modules.ControlCenter.Widgets
import "Wellbeing.js" as Wellbeing

DCard {
    id: root

    property var days: []
    property int firstDayOfWeek: 1
    property date anchor: new Date()
    property date today: anchor
    property string period: "week"
    property bool showTitle: true
    property bool fillHeight: true

    readonly property var periods: [
        {
            "value": "day",
            "text": I18n.tr("Day", "screen time range filter")
        },
        {
            "value": "week",
            "text": I18n.tr("Week", "screen time range filter")
        },
        {
            "value": "month",
            "text": I18n.tr("Month", "screen time range filter")
        }
    ]
    readonly property var apps: Wellbeing.topApps(Wellbeing.periodDays(days, anchor, firstDayOfWeek, period, today), WellbeingMetrics.listedApps)
    readonly property real longest: apps.length > 0 ? apps[0].seconds : 0
    readonly property real listHeight: Math.max(1, apps.length) * WellbeingMetrics.appRowHeight + Math.max(0, apps.length - 1) * DashMetrics.groupedListGap

    signal limitRequested(string appId)

    restRadius: DashMetrics.surfaceRadius
    color: DesignSystem.tahoe ? DashMetrics.panelCardColor : (DesignSystem.material ? surfaceColor : (tinted ? surfaceColor : DesignSystem.cardBg))
    border.width: DesignSystem.tahoe ? DashMetrics.cardBorderWidth : (DesignSystem.material ? Theme.layerOutlineWidth : DesignSystem.borderWidth)
    border.color: DesignSystem.tahoe ? DashMetrics.cardBorderColor : (DesignSystem.material ? Theme.outlineMedium : DesignSystem.borderColor)
    pad: Theme.spacingL
    implicitHeight: pad * 2 + header.height + Theme.spacingM + listHeight

    Item {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: DesignSystem.tahoe ? 26 : Theme.buttonHeightXS

        StyledText {
            anchors.left: parent.left
            anchors.right: DesignSystem.tahoe ? tahoePeriodGroup.left : periodGroup.left
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            visible: root.showTitle
            text: DesignSystem.tahoe ? I18n.tr("Most used apps", "screen time card title, apps ranked by time").toUpperCase() : I18n.tr("Most used apps", "screen time card title, apps ranked by time")
            font.pixelSize: DesignSystem.tahoe ? Math.max(10, Theme.fontSizeSmall - 1) : Theme.fontSizeLarge
            font.weight: DesignSystem.tahoe ? Font.DemiBold : Theme.fontWeightMedium
            font.letterSpacing: DesignSystem.tahoe ? 0.6 : 0
            color: DesignSystem.tahoe ? DesignSystem.textMuted : root.contentColor
            elide: Text.ElideRight
        }

        // macOS Tahoe segmented control
        Rectangle {
            id: tahoePeriodGroup
            visible: DesignSystem.tahoe
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: tahoePeriodRow.width + 6
            height: 26
            radius: height / 2
            color: Theme.macGlassControlFill
            border.width: 1
            border.color: Theme.macGlassBorderColor

            Row {
                id: tahoePeriodRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: root.periods

                    Rectangle {
                        id: seg
                        required property var modelData
                        readonly property bool selected: root.period === modelData.value

                        width: Math.max(46, segLabel.implicitWidth + 16)
                        height: 20
                        radius: height / 2
                        color: selected ? DesignSystem.selectedFill : "transparent"
                        border.width: selected ? 1 : 0
                        border.color: Theme.macGlassBorderStrong

                        StyledText {
                            id: segLabel
                            anchors.centerIn: parent
                            text: seg.modelData.text
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.weight: seg.selected ? Font.DemiBold : Font.Medium
                            color: seg.selected ? DesignSystem.textColor : DesignSystem.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.period = seg.modelData.value
                        }
                    }
                }
            }
        }

        DButtonGroup {
            id: periodGroup
            visible: !DesignSystem.tahoe
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: "small"
            checkEnabled: false
            model: root.periods.map(p => p.text)
            currentIndex: root.periods.findIndex(p => p.value === root.period)
            onSelectionChanged: (index, selected) => {
                if (selected)
                    root.period = root.periods[index].value;
            }
        }
    }

    StyledText {
        anchors.centerIn: listHost
        width: listHost.width - Theme.spacingL * 2
        visible: root.apps.length === 0
        text: I18n.tr("Nothing tracked yet", "empty state of the screen time app list")
        font.pixelSize: Theme.fontSizeMedium
        color: root.mutedColor
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }

    Loader {
        id: listHost
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.topMargin: Theme.spacingM
        height: root.fillHeight ? parent.height - y : root.listHeight
        sourceComponent: root.fillHeight ? scrolling : stacked
    }

    // a nested list view would take the wheel from the settings page
    Component {
        id: stacked

        Column {
            spacing: DesignSystem.tahoe ? 0 : DashMetrics.groupedListGap

            Repeater {
                model: root.apps

                AppRow {
                    width: parent.width
                }
            }
        }
    }

    Component {
        id: scrolling

        DListView {
            clip: true
            spacing: DesignSystem.tahoe ? 0 : DashMetrics.groupedListGap
            showScrollBar: false
            model: root.apps

            delegate: AppRow {
                width: ListView.view.width
            }
        }
    }

    component AppRow: DListItem {
        id: row

        required property var modelData
        required property int index

        readonly property string appId: modelData.appId
        readonly property int limitMinutes: WellbeingService.appLimitMinutes(appId)
        readonly property bool overLimit: limitMinutes > 0 && modelData.seconds >= limitMinutes * 60

        height: DesignSystem.tahoe ? 52 : WellbeingMetrics.appRowHeight
        surfaceColor: DesignSystem.tahoe ? "transparent" : root.chipColor
        firstInGroup: index === 0
        lastInGroup: index === root.apps.length - 1
        Accessible.name: WellbeingService.appName(appId)
        onClicked: root.limitRequested(appId)

        // Hairline divider between Tahoe rows
        Rectangle {
            visible: DesignSystem.tahoe && row.index < root.apps.length - 1
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS + 28 + Theme.spacingM
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingXS
            anchors.bottom: parent.bottom
            height: 1
            color: DesignSystem.dividerColor
        }

        // Tahoe Screen Time row: icon | name + duration over thin capsule bar | timer icon
        Item {
            visible: DesignSystem.tahoe
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingS
            anchors.rightMargin: Theme.spacingXS

            CcAppIcon {
                id: tahoeIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                appId: row.appId
                iconSize: 28
            }

            Column {
                anchors.left: tahoeIcon.right
                anchors.leftMargin: Theme.spacingM
                anchors.right: tahoeLimitBtn.left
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
                        color: row.overLimit ? (DesignSystem.tahoeSemantic ? "#ff453a" : Theme.error) : DesignSystem.textMuted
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
                        color: row.overLimit ? (DesignSystem.tahoeSemantic ? "#ff453a" : Theme.error) : (DesignSystem.tahoeSemantic ? "#0a84ff" : DesignSystem.accentColor)

                        Behavior on width {
                            enabled: DashMetrics.animationsEnabled
                            NumberAnimation {
                                duration: DashMetrics.meterDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }

            DActionButton {
                id: tahoeLimitBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: 26
                iconName: row.limitMinutes > 0 ? "timer" : "timer_off"
                iconColor: row.limitMinutes > 0 ? (DesignSystem.tahoeSemantic ? "#0a84ff" : DesignSystem.accentColor) : DesignSystem.textMuted
                tooltipText: row.limitMinutes > 0 ? I18n.tr("%1 min").arg(row.limitMinutes) : I18n.tr("Set limit", "button that opens the per-app screen time limit editor")
                onClicked: root.limitRequested(row.appId)
            }
        }

        CcAppIcon {
            id: icon
            visible: !DesignSystem.tahoe
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            appId: row.appId
            iconSize: Theme.iconSizeLarge
        }

        StyledText {
            id: name
            visible: !DesignSystem.tahoe
            anchors.left: icon.right
            anchors.leftMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            width: WellbeingMetrics.appNameWidth
            text: WellbeingService.appName(row.appId)
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: row.contentColor
            elide: Text.ElideRight
        }

        Rectangle {
            visible: !DesignSystem.tahoe
            anchors.left: name.right
            anchors.right: duration.left
            anchors.leftMargin: Theme.spacingM
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            height: DashMetrics.meterBarThickness
            radius: Theme.fullRadius(width, height)
            color: Theme.withAlpha(row.contentColor, Theme.stateLayerFocus)

            Rectangle {
                width: root.longest > 0 ? parent.width * row.modelData.seconds / root.longest : 0
                height: parent.height
                radius: parent.radius
                color: row.overLimit ? Theme.error : Theme.primary

                Behavior on width {
                    enabled: DashMetrics.animationsEnabled
                    NumberAnimation {
                        duration: DashMetrics.meterDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.standard
                    }
                }
            }
        }

        NumericText {
            id: duration
            visible: !DesignSystem.tahoe
            anchors.right: limitButton.left
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            reserveText: WellbeingService.formatDuration(10 * Wellbeing.secondsPerHour)
            text: WellbeingService.formatDuration(row.modelData.seconds)
            font.pixelSize: Theme.fontSizeMedium
            color: row.overLimit ? Theme.error : row.contentColor
        }

        DActionButton {
            id: limitButton
            visible: !DesignSystem.tahoe
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightXS
            iconName: row.limitMinutes > 0 ? "timer" : "timer_off"
            iconColor: row.limitMinutes > 0 ? Theme.primary : row.supportingContentColor
            tooltipText: row.limitMinutes > 0 ? I18n.tr("%1 min").arg(row.limitMinutes) : I18n.tr("Set limit", "button that opens the per-app screen time limit editor")
            onClicked: root.limitRequested(row.appId)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modules.DDash

Rectangle {
    id: root

    property bool daily: false
    property bool chartMode: true
    property var widgetOptions: ({})
    property bool live: false
    readonly property int visibleCount: (DesignSystem.tahoe && daily && chartMode) ? DashMetrics.dailyVisibleCount : Math.max(1, Math.min(daily ? DashMetrics.dailyVisibleCount : DashMetrics.chartHourlyCount, Math.floor(width / (DesignSystem.tahoe && !daily ? 76 : DashMetrics.gridRowUnit))))
    readonly property int defaultStartIndex: daily ? 0 : (WeatherService.weather.currentHourIndex ?? new Date().getHours())
    property int startIndex: defaultStartIndex
    readonly property var forecasts: (daily ? WeatherService.weather.forecast : WeatherService.weather.hourlyForecast) ?? []
    readonly property int maxStart: Math.max(0, forecasts.length - visibleCount)
    readonly property int defaultStart: Math.max(0, Math.min(maxStart, defaultStartIndex))
    readonly property int start: Math.max(0, Math.min(maxStart, startIndex))

    radius: DashMetrics.surfaceRadius
    color: DashMetrics.panelCardColor
    border.width: DashMetrics.cardBorderWidth
    border.color: DashMetrics.cardBorderColor

    function step(delta) {
        const next = Math.max(0, Math.min(maxStart, start + delta));
        if (next === start)
            return false;
        startIndex = next;
        return true;
    }

    Item {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Theme.spacingM
        anchors.rightMargin: Theme.spacingM
        anchors.topMargin: DesignSystem.tahoe ? Theme.spacingS + 2 : Theme.spacingM
        height: DesignSystem.tahoe ? 24 : Theme.buttonHeightS

        Row {
            id: title

            anchors.left: parent.left
            anchors.right: actions.visible ? actions.left : parent.right
            anchors.rightMargin: actions.visible ? Theme.spacingS : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: DesignSystem.tahoe ? 6 : Theme.spacingS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.daily ? "calendar_month" : "schedule"
                size: DesignSystem.tahoe ? Theme.iconSizeSmall : Theme.iconSize
                color: DesignSystem.tahoe ? DesignSystem.textMuted : Theme.onSurface
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, title.width - (DesignSystem.tahoe ? Theme.iconSizeSmall : Theme.iconSize) - title.spacing)
                text: DesignSystem.tahoe ? (root.daily ? I18n.tr("7-Day Forecast") : I18n.tr("Hourly Forecast")).toUpperCase() : (root.daily ? I18n.tr("Daily") : I18n.tr("Hourly"))
                font.pixelSize: DesignSystem.tahoe ? Math.max(10, Theme.fontSizeSmall - 1) : Theme.fontSizeLarge
                font.weight: DesignSystem.tahoe ? Font.DemiBold : Theme.fontWeightMedium
                font.letterSpacing: DesignSystem.tahoe ? 0.6 : 0
                color: DesignSystem.tahoe ? DesignSystem.textMuted : Theme.onSurface
                elide: Text.ElideRight
            }
        }

        Row {
            id: actions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: DesignSystem.tahoe ? 2 : Theme.spacingXS
            visible: root.maxStart > 0

            DActionButton {
                buttonSize: DesignSystem.tahoe ? 22 : Theme.buttonHeightS
                iconName: I18n.isRtl ? "chevron_right" : "chevron_left"
                Accessible.name: I18n.tr("Previous")
                enabled: root.start > 0
                onClicked: root.step(-1)
            }

            DActionButton {
                visible: !DesignSystem.tahoe
                buttonSize: Theme.buttonHeightS
                iconName: "today"
                Accessible.name: I18n.tr("Today")
                enabled: root.start !== root.defaultStart
                onClicked: root.startIndex = root.defaultStartIndex
            }

            DActionButton {
                buttonSize: DesignSystem.tahoe ? 22 : Theme.buttonHeightS
                iconName: I18n.isRtl ? "chevron_left" : "chevron_right"
                Accessible.name: I18n.tr("Next")
                enabled: root.start < root.maxStart
                onClicked: root.step(1)
            }
        }
    }

    Rectangle {
        id: tahoeDivider
        visible: DesignSystem.tahoe
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.leftMargin: Theme.spacingM
        anchors.rightMargin: Theme.spacingM
        anchors.topMargin: 6
        height: 1
        color: DesignSystem.dividerColor
    }

    Loader {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: DesignSystem.tahoe ? tahoeDivider.bottom : header.bottom
        anchors.bottom: parent.bottom
        active: root.live
        sourceComponent: !root.chartMode ? cards : (DesignSystem.tahoe ? (root.daily ? tahoeDaily : tahoeHourly) : chart)
    }

    Component {
        id: tahoeDaily
        WeatherDailyList {
            visibleCount: root.visibleCount
            startIndex: root.start
            onPageRequested: delta => root.step(delta)
        }
    }

    Component {
        id: tahoeHourly
        WeatherHourlyStrip {
            visibleCount: root.visibleCount
            startIndex: root.start
            onPageRequested: delta => root.step(delta)
        }
    }

    Component {
        id: chart
        WeatherForecastChart {
            daily: root.daily
            visibleCount: root.visibleCount
            startIndex: root.start
            defaultStartIndex: root.defaultStartIndex
            onPageRequested: delta => root.step(delta)
        }
    }

    Component {
        id: cards
        Item {
            Row {
                id: cardRow
                anchors.fill: parent
                anchors.topMargin: Theme.spacingS
                anchors.leftMargin: Theme.spacingM
                anchors.rightMargin: Theme.spacingM
                anchors.bottomMargin: Theme.spacingM
                spacing: Theme.spacingS
                Repeater {
                    model: root.forecasts.slice(root.start, root.start + root.visibleCount)
                    WeatherForecastCard {
                        required property var modelData
                        required property int index
                        width: (cardRow.width - cardRow.spacing * (root.visibleCount - 1)) / root.visibleCount
                        height: cardRow.height
                        daily: root.daily
                        dense: true
                        forecastData: modelData
                        isCurrent: root.start + index === root.defaultStartIndex
                    }
                }
            }

            StyledText {
                anchors.centerIn: parent
                visible: root.forecasts.length === 0
                text: I18n.tr("Forecast Not Available")
                color: Theme.onSurfaceVariant
            }
        }
    }
}

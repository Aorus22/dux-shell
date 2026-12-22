pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modules.DDash
import "../../../DCommon/Common/WheelInput.js" as WheelInput

Item {
    id: root

    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    property int startIndex: 0
    property int visibleCount: DashMetrics.chartHourlyCount

    signal pageRequested(int delta)

    readonly property var source: WeatherService.weather.hourlyForecast ?? []
    readonly property int maxStart: Math.max(0, source.length - visibleCount)
    readonly property int start: Math.max(0, Math.min(maxStart, startIndex))
    readonly property var slice: source.slice(start, start + visibleCount)
    readonly property var temps: slice.map(f => Number(f.temp) || 0)
    readonly property int nowIndex: (WeatherService.weather.currentHourIndex ?? new Date().getHours()) - start
    readonly property real columnWidth: slice.length > 0 ? (width - Theme.spacingM * 2) / slice.length : 0

    function visualIndex(index) {
        return I18n.isRtl ? slice.length - 1 - index : index;
    }

    function labelFor(f, index) {
        if (index === root.nowIndex)
            return I18n.tr("Now");
        if (!f.rawTime)
            return f.time ?? "--";
        return new Date(f.rawTime).toLocaleTimeString(I18n.locale(), SettingsData.use24HourClock ? "HH" : "h AP");
    }

    StyledText {
        anchors.centerIn: parent
        visible: root.slice.length === 0
        text: I18n.tr("Forecast Not Available")
        color: DesignSystem.textMuted
        font.pixelSize: Theme.fontSizeSmall
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            if (!WheelInput.isHorizontal(wheel) || root.maxStart === 0) {
                wheel.accepted = false;
                return;
            }
            const delta = WheelInput.dominantDelta(wheel.angleDelta);
            const step = delta > 0 ? -1 : 1;
            const next = root.start + step;
            if (delta !== 0 && next >= 0 && next <= root.maxStart)
                root.pageRequested(step);
            wheel.accepted = true;
        }
    }

    DSparkline {
        id: curve
        visible: root.slice.length > 1
        x: Theme.spacingM + root.columnWidth / 2
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spacingS
        width: Math.max(0, root.width - Theme.spacingM * 2 - root.columnWidth)
        height: Math.max(24, Math.min(44, root.height * 0.28))
        values: I18n.isRtl ? root.temps.slice().reverse() : root.temps
        autoRange: true
        showDots: false
        lineWidth: 1.5
        lineColor: DesignSystem.tahoeSemantic ? Qt.rgba(DesignSystem.textColor.r, DesignSystem.textColor.g, DesignSystem.textColor.b, 0.35) : Theme.primary
        fillOpacity: 0.08
        edgeExtension: root.columnWidth / 2
        insetTop: 4
        insetBottom: 4
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: curve.top
        anchors.leftMargin: Theme.spacingM
        anchors.rightMargin: Theme.spacingM
        anchors.topMargin: Theme.spacingS
        anchors.bottomMargin: Theme.spacingXS

        Repeater {
            model: root.slice

            Item {
                id: column

                required property var modelData
                required property int index

                readonly property bool isNow: index === root.nowIndex
                readonly property int precip: Number(modelData.precipitationProbability) || 0

                x: root.visualIndex(index) * root.columnWidth
                width: root.columnWidth
                height: parent.height

                Rectangle {
                    visible: column.isNow
                    anchors.fill: parent
                    anchors.leftMargin: 3
                    anchors.rightMargin: 3
                    radius: 12
                    color: Theme.macGlassControlFill
                    border.width: 1
                    border.color: Theme.macGlassBorderColor
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 4
                    spacing: 4

                    StyledText {
                        width: parent.width
                        text: root.labelFor(column.modelData, column.index)
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: column.isNow ? Font.DemiBold : Font.Medium
                        color: column.isNow ? DesignSystem.textColor : DesignSystem.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    DIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: WeatherService.getWeatherIcon(column.modelData.wCode || 0, column.modelData.isDay ?? true)
                        size: Theme.iconSize
                        filled: true
                        color: DesignSystem.textColor
                    }

                    StyledText {
                        width: parent.width
                        text: column.precip > 0 ? column.precip + "%" : " "
                        font.pixelSize: Math.max(9, Theme.fontSizeSmall - 2)
                        font.weight: Font.DemiBold
                        color: DesignSystem.accentColor
                        horizontalAlignment: Text.AlignHCenter
                    }

                    StyledText {
                        width: parent.width
                        text: WeatherService.formatTemp(column.modelData.temp) ?? "--"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: column.isNow ? Font.DemiBold : Font.Medium
                        color: DesignSystem.textColor
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}

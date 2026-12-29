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

    property int startIndex: 0
    property int visibleCount: DashMetrics.dailyVisibleCount

    signal pageRequested(int delta)

    readonly property var source: WeatherService.weather.forecast ?? []
    readonly property int maxStart: Math.max(0, source.length - visibleCount)
    readonly property int start: Math.max(0, Math.min(maxStart, startIndex))
    readonly property var slice: source.slice(start, start + visibleCount)

    readonly property real weekMin: {
        let min = Infinity;
        for (const f of source) {
            const v = Number(f.tempMin);
            if (Number.isFinite(v) && v < min)
                min = v;
        }
        return Number.isFinite(min) ? min : 0;
    }
    readonly property real weekMax: {
        let max = -Infinity;
        for (const f of source) {
            const v = Number(f.tempMax);
            if (Number.isFinite(v) && v > max)
                max = v;
        }
        return Number.isFinite(max) ? max : weekMin + 1;
    }
    readonly property real weekSpan: Math.max(1, weekMax - weekMin)
    readonly property real currentTemp: Number(WeatherService.weather.temp)
    readonly property real rowHeight: slice.length > 0 ? Math.max(24, (height - Theme.spacingS * 2) / slice.length) : 32

    function labelFor(f, index) {
        const absIndex = start + index;
        if (absIndex === 0)
            return I18n.tr("Today");
        return WeatherService.formatForecastDay(f.rawDate || f.rawSunrise, absIndex);
    }

    function ratioFor(temp) {
        const v = Number(temp);
        if (!Number.isFinite(v))
            return 0;
        return Math.max(0, Math.min(1, (v - weekMin) / weekSpan));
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
            if (WheelInput.isHorizontal(wheel) || root.maxStart === 0) {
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

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Theme.spacingM
        anchors.rightMargin: Theme.spacingM
        anchors.topMargin: Theme.spacingS

        Repeater {
            model: root.slice

            Item {
                id: row

                required property var modelData
                required property int index

                readonly property bool isToday: root.start + index === 0
                readonly property int precip: Number(modelData.precipitationProbability) || 0
                readonly property real startRatio: root.ratioFor(modelData.tempMin)
                readonly property real endRatio: Math.max(startRatio + 0.06, root.ratioFor(modelData.tempMax))
                readonly property real barWidth: Math.max(0, rangeTrack.width)
                readonly property real nowRatio: Math.max(startRatio, Math.min(endRatio, root.ratioFor(root.currentTemp)))

                width: parent.width
                height: root.rowHeight
                Accessible.role: Accessible.StaticText
                Accessible.name: root.labelFor(modelData, index) + " " + (WeatherService.formatTemp(modelData.tempMin) ?? "--") + " to " + (WeatherService.formatTemp(modelData.tempMax) ?? "--")

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: DesignSystem.dividerColor
                    visible: row.index < root.slice.length - 1
                }

                Item {
                    anchors.fill: parent

                    StyledText {
                        id: dayLabel
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(64, parent.width * 0.22)
                        text: root.labelFor(row.modelData, row.index)
                        font.pixelSize: Theme.fontSizeSmall + 1
                        font.weight: row.isToday ? Font.DemiBold : Font.Medium
                        color: row.isToday ? DesignSystem.textColor : DesignSystem.textColor
                        elide: Text.ElideRight
                    }

                    Item {
                        id: iconSlot
                        anchors.left: dayLabel.right
                        anchors.leftMargin: Theme.spacingXS
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: parent.height

                        DIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: row.precip > 0 ? -5 : 0
                            name: WeatherService.getWeatherIcon(row.modelData.wCode || 0, true)
                            size: Theme.iconSizeSmall + 2
                            filled: true
                            color: DesignSystem.textColor
                        }

                        StyledText {
                            visible: row.precip > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Math.max(0, (parent.height - 28) / 2)
                            text: row.precip + "%"
                            font.pixelSize: Math.max(9, Theme.fontSizeSmall - 2)
                            font.weight: Font.DemiBold
                            color: DesignSystem.accentColor
                        }
                    }

                    StyledText {
                        id: lowText
                        anchors.left: iconSlot.right
                        anchors.leftMargin: Theme.spacingXS
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        text: WeatherService.formatTemp(row.modelData.tempMin) ?? "--"
                        font.pixelSize: Theme.fontSizeSmall + 1
                        font.weight: Font.Medium
                        color: DesignSystem.textMuted
                    }

                    StyledText {
                        id: highText
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        text: WeatherService.formatTemp(row.modelData.tempMax) ?? "--"
                        font.pixelSize: Theme.fontSizeSmall + 1
                        font.weight: Font.DemiBold
                        color: DesignSystem.textColor
                    }

                    Rectangle {
                        id: rangeTrack
                        anchors.left: lowText.right
                        anchors.leftMargin: Theme.spacingS
                        anchors.right: highText.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        height: 5
                        radius: height / 2
                        color: Theme.macGlassControlFillStrong

                        Rectangle {
                            x: row.startRatio * row.barWidth
                            width: Math.max(height, (row.endRatio - row.startRatio) * row.barWidth)
                            height: parent.height
                            radius: height / 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0.0
                                    color: DesignSystem.tahoeSemantic ? "#5ac8fa" : DesignSystem.accentColor
                                }
                                GradientStop {
                                    position: 0.5
                                    color: DesignSystem.tahoeSemantic ? "#ffd60a" : Qt.lighter(DesignSystem.accentColor, 1.15)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: DesignSystem.tahoeSemantic ? "#ff9f0a" : DesignSystem.accentColor
                                }
                            }
                        }

                        Rectangle {
                            visible: row.isToday && Number.isFinite(root.currentTemp)
                            width: 8
                            height: 8
                            radius: 4
                            x: Math.max(0, Math.min(row.barWidth - width, row.nowRatio * row.barWidth - width / 2))
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#ffffff"
                            border.width: 1.5
                            border.color: Qt.rgba(0, 0, 0, 0.35)
                        }
                    }
                }
            }
        }
    }
}

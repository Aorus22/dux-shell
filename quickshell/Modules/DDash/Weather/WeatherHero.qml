import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modules.DDash
import "WeatherVisuals.js" as Visuals

Rectangle {
    id: root

    property bool showCity: false
    property bool showSunTimes: true
    property var widgetOptions: ({})
    property string tone: widgetOptions.tone ?? "primary"
    property bool flat: false
    readonly property bool wide: width >= Theme.smallBreakpoint
    readonly property var weather: WeatherService.weather
    readonly property var todayForecast: (weather.forecast && weather.forecast.length > 0) ? weather.forecast[0] : null
    readonly property string cityText: [weather.city, weather.country].filter(s => !!s).join(", ")
    readonly property string tempText: WeatherService.formatTemp(weather.temp) ?? "--"
    readonly property string conditionText: WeatherService.getWeatherCondition(weather.wCode)
    readonly property string feelsLikeText: I18n.tr("Feels Like %1°").arg(WeatherService.formatTemp(weather.feelsLike ?? weather.temp, false) ?? "--")
    readonly property string highLowText: todayForecast ? ("H:" + (WeatherService.formatTemp(todayForecast.tempMax) ?? "--") + "  L:" + (WeatherService.formatTemp(todayForecast.tempMin) ?? "--")) : ""
    readonly property bool tahoeBanner: DesignSystem.tahoe && height < 140

    implicitHeight: DesignSystem.tahoe ? DashMetrics.gridRowUnit : ((wide ? Math.max(details.implicitHeight, temperature.implicitHeight) : details.implicitHeight) + Theme.spacingL * 2)
    radius: DashMetrics.surfaceRadius
    color: flat ? "transparent" : (DesignSystem.material ? toneColors.surfaceColor : (DesignSystem.tahoe ? (DesignSystem.tahoeSemantic ? DashMetrics.panelCardColor : toneColors.surfaceColor) : (toneColors.tinted ? toneColors.surfaceColor : DesignSystem.cardBg)))
    border.width: flat ? 0 : DashMetrics.cardBorderWidth
    border.color: DashMetrics.cardBorderColor

    DTone {
        id: toneColors
        tone: root.tone
        floatingWindow: !!Theme.isFloatingWindow(root)
    }

    // macOS Tahoe horizontal hero banner (default 4×1)
    Item {
        visible: root.tahoeBanner
        anchors.fill: parent
        anchors.leftMargin: Theme.spacingL + 4
        anchors.rightMargin: Theme.spacingL + 4

        Row {
            id: tahoeBannerLeft
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingM

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: WeatherService.getWeatherIcon(root.weather.wCode, root.weather.isDay)
                size: 38
                filled: true
                color: DesignSystem.textColor
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.tempText
                color: DesignSystem.textColor
                font.pixelSize: 44
                font.weight: Font.Light
            }
        }

        Column {
            anchors.left: tahoeBannerLeft.right
            anchors.leftMargin: Theme.spacingL
            anchors.right: tahoeBannerRight.visible ? tahoeBannerRight.left : parent.right
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            StyledText {
                visible: root.cityText !== ""
                width: parent.width
                text: root.cityText
                color: DesignSystem.textColor
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            StyledText {
                width: parent.width
                text: root.conditionText + "  ·  " + root.feelsLikeText
                color: DesignSystem.textMuted
                font.pixelSize: Theme.fontSizeSmall + 1
                font.weight: Font.Normal
                elide: Text.ElideRight
            }
        }

        Column {
            id: tahoeBannerRight
            visible: root.highLowText !== ""
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            StyledText {
                anchors.right: parent.right
                text: root.todayForecast ? (I18n.tr("H") + ": " + (WeatherService.formatTemp(root.todayForecast.tempMax) ?? "--")) : ""
                color: DesignSystem.textColor
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
            }

            StyledText {
                anchors.right: parent.right
                text: root.todayForecast ? (I18n.tr("L") + ": " + (WeatherService.formatTemp(root.todayForecast.tempMin) ?? "--")) : ""
                color: DesignSystem.textMuted
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Normal
            }
        }
    }

    // macOS Tahoe centered hero stack (when resized taller)
    Column {
        visible: DesignSystem.tahoe && !root.tahoeBanner
        anchors.centerIn: parent
        width: Math.max(0, parent.width - Theme.spacingL * 2)
        spacing: 4

        StyledText {
            visible: root.cityText !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.cityText
            color: DesignSystem.textColor
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: WeatherService.getWeatherIcon(root.weather.wCode, root.weather.isDay)
                size: 40
                filled: true
                color: DesignSystem.textColor
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.tempText
                color: DesignSystem.textColor
                font.pixelSize: 52
                font.weight: Font.Light
            }
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.conditionText
            color: DesignSystem.textMuted
            font.pixelSize: Theme.fontSizeMedium
            elide: Text.ElideRight
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.highLowText !== "" ? (root.highLowText + "  ·  " + root.feelsLikeText) : root.feelsLikeText
            color: DesignSystem.textMuted
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideRight
        }
    }

    Column {
        id: details
        visible: !DesignSystem.tahoe
        anchors.left: parent.left
        anchors.leftMargin: root.wide ? Theme.fontSizeDisplay * 3 + Theme.spacingL * 2 : Theme.spacingL
        anchors.right: parent.right
        anchors.rightMargin: root.wide ? emblem.width + Theme.spacingL * 2 : Theme.spacingL
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        StyledText {
            id: city
            visible: root.showCity && root.cityText !== ""
            width: parent.width
            text: root.cityText
            color: toneColors.contentColor
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            elide: Text.ElideRight
        }

        Item {
            visible: !root.wide
            width: parent.width
            height: temperature.implicitHeight
        }

        StyledText {
            width: parent.width
            text: WeatherService.getWeatherCondition(root.weather.wCode)
            color: toneColors.contentColor
            font.pixelSize: Theme.fontSizeLarge
            wrapMode: Text.WordWrap
        }

        StyledText {
            width: parent.width
            text: I18n.tr("Feels Like %1°").arg(WeatherService.formatTempPair(root.weather.feelsLike ?? root.weather.temp, root.weather.feelsLikeF ?? root.weather.tempF, false) ?? "--")
            color: toneColors.contentColor
            font.pixelSize: Theme.fontSizeSmall
            wrapMode: Text.WordWrap
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingS
            visible: root.showSunTimes

            Repeater {
                model: [
                    {
                        icon: "sunrise",
                        label: I18n.tr("Sunrise", "sunrise time label, also time of day period name"),
                        time: root.weather.rawSunrise ? WeatherService.formatTime(root.weather.rawSunrise) : root.weather.sunrise
                    },
                    {
                        icon: "sunset",
                        label: I18n.tr("Sunset", "sunset time label, also time of day period name"),
                        time: root.weather.rawSunset ? WeatherService.formatTime(root.weather.rawSunset) : root.weather.sunset
                    }
                ]

                Row {
                    id: sunTime
                    required property var modelData
                    spacing: Theme.spacingXS
                    Accessible.role: Accessible.StaticText
                    Accessible.name: modelData.label + " " + (modelData.time || "--")

                    DNFIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: sunTime.modelData.icon
                        size: Theme.iconSizeSmall
                        color: toneColors.contentColor

                        StateLayer {
                            acceptedButtons: Qt.NoButton
                            cursorShape: Qt.ArrowCursor
                            stateColor: "transparent"
                            enableRipple: false
                            tooltipText: sunTime.modelData.label
                        }
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: sunTime.modelData.time || "--"
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                        color: toneColors.contentColor
                    }
                }
            }
        }
    }

    StyledText {
        id: temperature
        visible: !DesignSystem.tahoe
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingL
        y: root.wide ? (root.height - height) / 2 : details.y + (root.showCity && root.cityText !== "" ? city.height + Theme.spacingXS : 0)
        width: root.wide ? Theme.fontSizeDisplay * 3 : details.width - emblem.width - Theme.spacingS
        text: WeatherService.formatTempPair(root.weather.temp, root.weather.tempF) ?? "--"
        color: toneColors.contentColor
        font.pixelSize: Theme.fontSizeDisplay * 1.5
        font.weight: Theme.fontWeightMedium
        minimumPixelSize: Theme.fontSizeXXLarge
        fontSizeMode: Text.HorizontalFit
    }

    DMaterialShape {
        id: emblem
        visible: !DesignSystem.tahoe
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingL
        anchors.top: parent.top
        anchors.topMargin: root.wide ? (root.height - height) / 2 : Theme.spacingL + (root.showCity && root.cityText !== "" ? Theme.fontSizeMedium + Theme.spacingXS : 0)
        width: Math.min(Theme.iconSize * 4, root.height - Theme.spacingL * 2)
        height: width
        shape: Visuals.conditionShape(root.weather.wCode, root.weather.isDay)
        color: Theme.primary

        DIcon {
            anchors.centerIn: parent
            name: WeatherService.getWeatherIcon(root.weather.wCode, root.weather.isDay)
            size: parent.width / 2
            color: Theme.onPrimary
        }
    }
}

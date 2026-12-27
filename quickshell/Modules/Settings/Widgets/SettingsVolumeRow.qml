pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets

SettingsRow {
    id: root

    property alias volume: control.volume
    property alias maximum: control.maximum
    property alias muted: control.muted
    property string glyph: "volume_up"
    property string imageSource: ""
    // The badge mutes when it shows a glyph; an app icon stays an icon and gets a separate button
    property bool canMute: true

    signal volumeMoved(int newValue)
    signal muteToggled

    singleLineTitle: true

    leading: Item {
        width: SettingsMetrics.heroLeadingSize
        height: width

        DActionButton {
            anchors.fill: parent
            visible: root.imageSource === "" && root.canMute
            buttonSize: parent.width
            iconName: root.glyph
            iconSize: Theme.iconSizeMedium
            iconColor: root.muted ? Theme.error : SettingsMetrics.contentTextColor
            backgroundColor: SettingsMetrics.controlColor
            tooltipText: root.muted ? I18n.tr("Unmute") : I18n.tr("Mute")
            Accessible.name: tooltipText
            onClicked: root.muteToggled()
        }

        Rectangle {
            anchors.fill: parent
            visible: root.imageSource === "" && !root.canMute
            radius: Theme.fullRadius(width, height)
            color: SettingsMetrics.controlColor

            DIcon {
                anchors.centerIn: parent
                name: root.glyph
                size: Theme.iconSizeMedium
                color: SettingsMetrics.contentTextColor
            }
        }

        Image {
            anchors.fill: parent
            visible: root.imageSource !== ""
            source: root.imageSource
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectFit
        }
    }

    InlineVolumeSlider {
        id: control
        anchors.verticalCenter: parent?.verticalCenter
        sliderWidth: Math.min(SettingsMetrics.inlineSliderMaxWidth, root.width * SettingsMetrics.inlineSliderRatio)
        showMute: root.canMute && root.imageSource !== ""
        accessibleName: root.title
        onVolumeMoved: newValue => root.volumeMoved(newValue)
        onMuteToggled: root.muteToggled()
    }
}

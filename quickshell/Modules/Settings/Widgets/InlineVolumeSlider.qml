pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets

Row {
    id: root

    property int volume: 0
    property alias minimum: slider.minimum
    property alias maximum: slider.maximum
    property alias step: slider.step
    property alias sliderWidth: slider.width
    property bool muted: false
    property bool showMute: false
    property string accessibleName: ""
    readonly property int shownValue: slider.isDragging ? slider.value : volume
    property string valueText: shownValue + "%"

    signal volumeMoved(int newValue)
    signal muteToggled

    spacing: Theme.spacingS

    DActionButton {
        visible: root.showMute
        anchors.verticalCenter: parent.verticalCenter
        iconName: root.muted ? "volume_off" : "volume_up"
        iconSize: Theme.iconSizeMedium
        iconColor: root.muted ? Theme.error : SettingsMetrics.mutedTextColor
        tooltipText: root.muted ? I18n.tr("Unmute") : I18n.tr("Mute")
        Accessible.name: tooltipText
        onClicked: root.muteToggled()
    }

    DSlider {
        id: slider
        anchors.verticalCenter: parent.verticalCenter
        minimum: 0
        maximum: 100
        showValue: false
        wheelEnabled: false
        upDownKeysStep: false
        opacity: root.muted ? SettingsMetrics.disabledOpacity : 1
        Accessible.name: root.accessibleName
        onSliderValueChanged: newValue => root.volumeMoved(newValue)
    }

    Binding {
        target: slider
        property: "value"
        value: Math.max(slider.minimum, Math.min(slider.maximum, root.volume))
        restoreMode: Binding.RestoreNone
        when: !slider.isDragging
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(SettingsMetrics.inlineValueWidth, implicitWidth)
        text: root.valueText
        font.pixelSize: Theme.fontSizeSmall
        font.features: {
            "tnum": 1
        }
        color: SettingsMetrics.mutedTextColor
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignRight
    }
}

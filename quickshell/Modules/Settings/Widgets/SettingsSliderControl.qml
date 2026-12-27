import QtQuick
import qs.Common
import qs.DCommon.Widgets

Row {
    id: root

    property real value: 0
    property alias minimum: slider.minimum
    property alias maximum: slider.maximum
    property alias step: slider.step
    property alias showStops: slider.showStops
    property alias showValue: slider.showValue
    property alias unit: slider.unit
    property alias decimals: slider.decimals
    property alias size: slider.size
    property alias trackGradient: slider.trackGradient
    readonly property alias currentValue: slider.value
    property bool wheelEnabled: false
    property string accessibleName: ""
    property string accessibleDescription: ""
    property bool showReset: false
    readonly property bool inline: SettingsMetrics.isTahoe
    property string valueText: ""

    readonly property int stepAmount: Math.max(1, step)

    signal sliderValueChanged(int newValue)
    signal sliderDragFinished(int finalValue)
    signal resetRequested

    function nudge(direction) {
        const next = Math.max(minimum, Math.min(maximum, slider.value + direction * stepAmount));
        if (next === slider.value)
            return;
        slider.value = next;
        sliderValueChanged(next);
        sliderDragFinished(next);
    }

    function resync() {
        slider.value = Math.round(value);
    }

    onValueChanged: resync()
    spacing: Theme.spacingS

    DActionButton {
        visible: !root.inline
        buttonSize: Theme.iconButtonSize
        iconName: "remove"
        Accessible.name: I18n.tr("Decrease", "verb, minus button next to a settings slider")
        iconSize: Theme.iconSizeMedium
        iconColor: Theme.surfaceVariantText
        enabled: root.enabled && slider.value > slider.minimum
        anchors.verticalCenter: parent.verticalCenter
        onClicked: root.nudge(-1)
    }

    DSlider {
        id: slider
        upDownKeysStep: false
        Accessible.name: root.accessibleName
        Accessible.description: root.accessibleDescription
        size: "s"
        width: parent.width - (root.inline ? valueLabel.width + parent.spacing : (Theme.iconButtonSize + parent.spacing) * 2)
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.enabled
        wheelEnabled: root.wheelEnabled
        insetIcon: root.showReset ? "restart_alt" : ""
        insetIconPosition: "end"
        insetIconClickable: true
        insetIconTooltip: I18n.tr("Reset to default")
        onInsetIconClicked: root.resetRequested()
        Component.onCompleted: value = Math.round(root.value)
        onSliderValueChanged: newValue => root.sliderValueChanged(newValue)
        onSliderDragFinished: finalValue => root.sliderDragFinished(finalValue)
    }

    StyledText {
        id: valueLabel
        visible: root.inline
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(SettingsMetrics.inlineValueWidth, implicitWidth)
        text: root.valueText || slider.formatValue(slider.value)
        font.pixelSize: Theme.fontSizeSmall
        font.features: {
            "tnum": 1
        }
        color: SettingsMetrics.mutedTextColor
        opacity: root.enabled ? 1 : SettingsMetrics.disabledOpacity
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignRight
    }

    DActionButton {
        visible: !root.inline
        buttonSize: Theme.iconButtonSize
        iconName: "add"
        Accessible.name: I18n.tr("Increase", "verb, plus button next to a settings slider")
        iconSize: Theme.iconSizeMedium
        iconColor: Theme.surfaceVariantText
        enabled: root.enabled && slider.value < slider.maximum
        anchors.verticalCenter: parent.verticalCenter
        onClicked: root.nudge(1)
    }
}

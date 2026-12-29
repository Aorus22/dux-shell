pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

SettingsRow {
    id: root

    required property var deviceNode
    property bool isInput: false
    property bool isHidden: false
    property bool expanded: false

    readonly property string nodeName: deviceNode?.name ?? ""
    readonly property bool selected: !!deviceNode && deviceNode === (isInput ? AudioService.source : AudioService.sink)
    readonly property bool hasCustomAlias: AudioService.hasDeviceAlias(nodeName)
    readonly property var card: isInput ? null : AudioService.cardForSink(deviceNode)
    readonly property string connection: {
        if (deviceNode?.isStream)
            return I18n.tr("Virtual", "audio device type, a software device such as a loopback");
        const name = nodeName.toLowerCase();
        if (name.includes("bluez"))
            return I18n.tr("Bluetooth");
        if (name.includes("hdmi"))
            return "HDMI";
        if (name.includes("usb"))
            return "USB";
        if (name.includes("pci") || name.includes("platform"))
            return I18n.tr("Built-in", "audio device type, part of the computer");
        return I18n.tr("Virtual", "audio device type, a software device such as a loopback");
    }

    function formatBalance(value) {
        if (value === 0)
            return I18n.tr("Center");
        return (value < 0 ? I18n.tr("Left") : I18n.tr("Right")) + " " + Math.abs(value) + "%";
    }

    signal selectRequested
    signal detailsRequested
    signal renameRequested
    signal visibilityToggled
    signal disableRequested

    title: AudioService.displayName(deviceNode)
    singleLineTitle: true
    subtitle: hasCustomAlias ? connection + " · " + AudioService.originalName(deviceNode) : connection
    iconName: {
        if (!isInput)
            return AudioService.sinkIcon(deviceNode);
        const name = nodeName.toLowerCase();
        return name.includes("bluez") || name.includes("usb") ? "headset_mic" : "mic";
    }
    iconBox: true
    iconBoxColor: selected ? Theme.primary : SettingsMetrics.controlColor
    iconBoxIconColor: selected ? Theme.onPrimary : SettingsMetrics.contentTextColor
    clickable: !isHidden && !selected && !deviceNode?.isStream
    onClicked: selectRequested()

    DIcon {
        anchors.verticalCenter: parent?.verticalCenter
        visible: root.selected && !root.isHidden
        name: "check"
        size: Theme.iconSizeMedium
        color: Theme.primary
    }

    DActionButton {
        anchors.verticalCenter: parent?.verticalCenter
        visible: !root.isHidden
        iconName: "info"
        iconFilled: root.expanded
        iconSize: Theme.iconSizeMedium
        iconColor: root.expanded ? Theme.primary : SettingsMetrics.mutedTextColor
        tooltipText: I18n.tr("Details")
        Accessible.name: I18n.tr("Details")
        onClicked: root.detailsRequested()
    }

    DButton {
        anchors.verticalCenter: parent?.verticalCenter
        visible: root.isHidden
        buttonHeight: Theme.buttonHeightXS
        variant: "tonal"
        text: I18n.tr("Show")
        onClicked: root.visibilityToggled()
    }

    body: Loader {
        readonly property real indent: SettingsMetrics.heroLeadingSize + Theme.spacingL

        x: indent
        width: parent.width - indent
        active: root.expanded && !root.isHidden
        visible: active

        sourceComponent: Column {
            spacing: Theme.spacingS

            Item {
                visible: !root.isInput
                width: parent.width
                height: maxVolume.height

                StyledText {
                    anchors.left: parent.left
                    anchors.right: maxVolume.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Max volume")
                    font.pixelSize: Theme.fontSizeMedium
                    color: SettingsMetrics.contentTextColor
                    horizontalAlignment: Text.AlignLeft
                }

                InlineVolumeSlider {
                    id: maxVolume
                    anchors.right: parent.right
                    sliderWidth: Math.min(SettingsMetrics.inlineSliderMaxWidth, root.width * SettingsMetrics.inlineSliderRatio)
                    minimum: 100
                    maximum: 200
                    step: 5
                    volume: SessionData.deviceMaxVolumes[root.nodeName] ?? 100
                    accessibleName: I18n.tr("Max volume")
                    onVolumeMoved: newValue => SessionData.setDeviceMaxVolume(root.nodeName, newValue)
                }
            }

            Item {
                visible: !root.isInput && AudioService.supportsBalance(root.deviceNode)
                width: parent.width
                height: balance.height

                StyledText {
                    anchors.left: parent.left
                    anchors.right: balance.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Balance", "Audio settings: channel balance slider")
                    font.pixelSize: Theme.fontSizeMedium
                    color: SettingsMetrics.contentTextColor
                    horizontalAlignment: Text.AlignLeft
                }

                InlineVolumeSlider {
                    id: balance
                    anchors.right: parent.right
                    sliderWidth: maxVolume.sliderWidth
                    minimum: -100
                    maximum: 100
                    step: 5
                    volume: SessionData.deviceBalances[root.nodeName] ?? 0
                    valueText: root.formatBalance(shownValue)
                    accessibleName: I18n.tr("Balance", "Audio settings: channel balance slider")
                    onVolumeMoved: newValue => AudioService.setDeviceBalance(root.deviceNode, newValue)
                }
            }

            Item {
                width: parent.width
                height: actions.height

                StyledText {
                    anchors.left: parent.left
                    anchors.right: actions.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.nodeName
                    font.pixelSize: Theme.fontSizeSmall
                    color: SettingsMetrics.mutedTextColor
                    elide: Text.ElideMiddle
                    horizontalAlignment: Text.AlignLeft
                }

                Row {
                    id: actions
                    anchors.right: parent.right
                    spacing: Theme.spacingS

                    DButton {
                        buttonHeight: Theme.buttonHeightXS
                        variant: "tonal"
                        text: I18n.tr("Rename")
                        onClicked: root.renameRequested()
                    }

                    DButton {
                        buttonHeight: Theme.buttonHeightXS
                        variant: "tonal"
                        text: I18n.tr("Hide")
                        onClicked: root.visibilityToggled()
                    }

                    DButton {
                        visible: root.card !== null
                        buttonHeight: Theme.buttonHeightXS
                        variant: "tonal"
                        textColor: Theme.error
                        text: I18n.tr("Disable", "audio settings button that turns a sound card off")
                        onClicked: root.disableRequested()
                    }
                }
            }
        }
    }
}

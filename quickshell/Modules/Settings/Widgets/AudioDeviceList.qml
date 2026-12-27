pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets

Column {
    id: root

    property bool isInput: false
    property var devices: []
    property string expandedDevice: ""
    property bool showHidden: false

    readonly property var hiddenNames: (isInput ? SessionData.hiddenInputDeviceNames : SessionData.hiddenOutputDeviceNames) ?? []
    readonly property var shownDevices: devices.filter(d => !hiddenNames.includes(d.name))
    // Hidden names persist for absent devices (unplugged, card disabled), so count only the present ones
    readonly property var hiddenDevices: devices.filter(d => hiddenNames.includes(d.name))

    signal renameRequested(var device)
    signal disableRequested(var card)

    function setHidden(name, hidden) {
        const names = hiddenNames.filter(n => n !== name);
        if (hidden)
            names.push(name);
        if (isInput)
            SessionData.setHiddenInputDeviceNames(names);
        else
            SessionData.setHiddenOutputDeviceNames(names);
    }

    width: parent?.width ?? 0
    spacing: SettingsMetrics.groupGap

    Repeater {
        model: ScriptModel {
            values: root.shownDevices
        }

        delegate: AudioDeviceRow {
            required property var modelData

            deviceNode: modelData
            isInput: root.isInput
            expanded: root.expandedDevice === nodeName
            onSelectRequested: root.isInput ? AudioService.setDefaultSourceByName(nodeName) : AudioService.setDefaultSinkByName(nodeName)
            onDetailsRequested: root.expandedDevice = expanded ? "" : nodeName
            onRenameRequested: root.renameRequested(deviceNode)
            onVisibilityToggled: root.setHidden(nodeName, true)
            onDisableRequested: root.disableRequested(card)
        }
    }

    SettingsRow {
        visible: root.devices.length === 0
        title: root.isInput ? I18n.tr("No input devices found", "Audio settings empty state") : I18n.tr("No output devices found", "Audio settings empty state")
        titleColor: SettingsMetrics.mutedTextColor
    }

    SettingsRow {
        visible: root.hiddenDevices.length > 0
        clickable: true
        title: I18n.tr("Hidden (%1)", "count of hidden audio devices").arg(root.hiddenDevices.length)
        titleColor: SettingsMetrics.mutedTextColor
        onClicked: root.showHidden = !root.showHidden

        DIcon {
            anchors.verticalCenter: parent?.verticalCenter
            name: root.showHidden ? "expand_less" : "expand_more"
            size: Theme.iconSizeMedium
            color: SettingsMetrics.mutedTextColor
        }
    }

    Repeater {
        model: ScriptModel {
            values: root.showHidden ? root.hiddenDevices : []
        }

        delegate: AudioDeviceRow {
            required property var modelData

            deviceNode: modelData
            isInput: root.isInput
            isHidden: true
            onVisibilityToggled: root.setHidden(nodeName, false)
        }
    }
}

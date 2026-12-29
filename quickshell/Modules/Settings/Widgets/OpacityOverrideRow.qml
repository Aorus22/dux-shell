pragma ComponentBehavior: Bound

import QtQuick
import qs.Common

// [patch lokal] surface opacity of one bar or dock: shell default, follow the background effect, or its own value
Item {
    id: root

    readonly property bool isSettingsRow: true

    property string tab: ""
    property var tags: []
    property string settingKey: ""

    required property var config
    property bool isDock: false
    readonly property string mode: config?.opacityMode ?? (config?.followInterfaceStyle === false ? "override" : "default")
    readonly property bool overridden: mode === "override"
    readonly property real transparency: config?.transparency ?? 1

    readonly property bool standalone: !(parent?.isSettingsGroupHost ?? false)
    readonly property bool firstInGroup: standalone || parent.isEdge(root, true)
    readonly property bool lastInGroup: standalone || parent.isEdge(root, false)

    function update(patch) {
        if (!config)
            return;
        if (isDock)
            SettingsData.updateDockConfig(config.id, patch);
        else
            SettingsData.updateBarConfig(config.id, patch);
    }

    width: parent?.width ?? 0
    height: column.height

    Column {
        id: column
        width: parent.width

        SettingsButtonGroupRow {
            width: parent.width
            paintBackground: false
            topRadius: root.firstInGroup ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius
            bottomRadius: root.lastInGroup && !root.overridden ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius
            tab: root.tab
            tags: root.tags
            settingKey: root.settingKey
            text: I18n.tr("Opacity mode")
            model: [I18n.tr("Default"), I18n.tr("Follow blur"), I18n.tr("Override")]
            values: ["default", "follow_blur", "override"]
            value: root.mode
            fallbackValue: "default"
            modified: root.mode !== "default"
            onResetRequested: root.update({
                opacityMode: "default",
                followInterfaceStyle: true,
                transparency: 1
            })
            onValueSelected: value => root.update({
                    opacityMode: value,
                    followInterfaceStyle: value !== "override"
                })
        }

        SettingsSliderRow {
            width: parent.width
            paintBackground: false
            topRadius: SettingsMetrics.groupInnerRadius
            bottomRadius: root.lastInGroup ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius
            visible: root.overridden
            text: I18n.tr("Opacity")
            value: Math.round(root.transparency * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            modified: root.transparency !== 1
            onResetRequested: root.update({
                transparency: 1
            })
            onSliderDragFinished: finalValue => root.update({
                    transparency: finalValue / 100
                })
        }
    }
}

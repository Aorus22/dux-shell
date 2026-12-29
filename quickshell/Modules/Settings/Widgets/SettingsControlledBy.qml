pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

SettingsRow {
    id: root

    property string target: ""
    property string section: ""
    property string settingLabel: ""
    property string reason: ""
    property var parentModal: null

    readonly property string resolvedTarget: target || "frame"
    iconName: {
        switch (resolvedTarget) {
        case "surfaces":
            return "layers";
        case "shadows":
            return "tonality";
        case "appearance":
            return "rounded_corner";
        default:
            return "frame_source";
        }
    }
    readonly property string buttonText: {
        switch (resolvedTarget) {
        case "surfaces":
            return I18n.tr("Interface style");
        case "shadows":
            return I18n.tr("Shadows");
        case "appearance":
            return I18n.tr("Open Appearance", "settings: button that opens the bar Appearance tab");
        default:
            return I18n.tr("Open Frame", "settings: button that opens the Frame tab");
        }
    }
    readonly property string tabName: {
        switch (resolvedTarget) {
        case "surfaces":
            return "theme_surfaces";
        case "shadows":
            return "surface_shadows";
        case "appearance":
            return "dankbar_appearance";
        default:
            return section === "frameConnectedOptions" ? "dankbar_settings" : "dankbar_appearance";
        }
    }

    title: settingLabel
    subtitle: reason

    DButton {
        anchors.verticalCenter: parent.verticalCenter
        text: root.buttonText
        variant: "tonal"
        buttonHeight: Theme.buttonHeightXS
        onClicked: {
            if (!root.parentModal)
                return;
            if (root.section)
                SettingsSearchService.navigateToSection(root.section);
            root.parentModal.navigateTo(root.tabName);
        }
    }
}

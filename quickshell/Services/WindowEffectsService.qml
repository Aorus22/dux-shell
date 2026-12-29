pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Services.Compositor
import "Compositor/WindowEffects.js" as WindowEffects

// Compositor-side window effects: glass blur, paper, rain and snow.
Singleton {
    id: root

    readonly property var backend: CompositorService.backend
    readonly property bool blurAvailable: backend.supportsEffect("blur")
    readonly property bool paperAvailable: backend.supportsEffect("paper")
    readonly property bool rainAvailable: backend.supportsEffect("rain")
    readonly property bool snowAvailable: backend.supportsEffect("snow")

    readonly property bool paperEnabled: SettingsData.paperModeEnabled ?? false
    readonly property bool rainEnabled: SettingsData.rainGlassEnabled ?? false
    readonly property bool snowEnabled: SettingsData.snowGlassEnabled ?? false
    readonly property bool outdoorSnowEnabled: SettingsData.snowOutdoorEnabled ?? false
    readonly property bool snowOverlayEnabled: SettingsData.snowOverlayEnabled ?? false
    readonly property var snow: WindowEffects.values("snow", SettingsData)

    // Effects that fight over the same surfaces: the one just enabled wins
    onPaperEnabledChanged: {
        if (paperEnabled)
            _disable("blurEnabled");
    }
    onRainEnabledChanged: {
        if (rainEnabled)
            _disable("paperModeEnabled");
    }
    onSnowEnabledChanged: {
        if (!snowEnabled)
            return;
        _disable("rainGlassEnabled");
        _disable("paperModeEnabled");
    }
    onOutdoorSnowEnabledChanged: {
        if (outdoorSnowEnabled)
            _disable("rainOutdoorEnabled");
    }

    function _disable(key) {
        if (SettingsData[key])
            SettingsData.set(key, false);
    }

    function disableSnow() {
        SettingsData.set("snowOverlayEnabled", false);
        SettingsData.set("snowOutdoorEnabled", false);
        SettingsData.set("snowGlassEnabled", false);
    }

    function _command(name) {
        return backend.supportsEffect(name) ? backend.effectCommand(name, WindowEffects.args(name, SettingsData, Theme.isLightMode ?? false)) : [];
    }

    // Startup delays are staggered so the helpers do not compete with the first frames
    SettingCommand {
        name: "snow"
        command: root._command("snow")
        startupDelay: 750
    }

    SettingCommand {
        name: "paper"
        command: root._command("paper")
        startupDelay: 1000
    }

    SettingCommand {
        name: "rain"
        command: root._command("rain")
        startupDelay: 1150
    }

    SettingCommand {
        name: "blur"
        command: root._command("blur")
        startupDelay: 1300
        settleDelay: 180
    }
}

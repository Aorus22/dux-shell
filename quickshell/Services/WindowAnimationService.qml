pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Services.Compositor

// Minimize animation settings, and where on the dock each app's windows fly to.
Singleton {
    id: root

    readonly property var backend: CompositorService.backend
    readonly property bool available: backend.supportsWindowAnimations

    readonly property string minimizeStyle: {
        const style = String(SettingsData.windowMinimizeStyle ?? "windows").trim().toLowerCase();
        return ["windows", "macos", "classic", "off"].includes(style) ? style : "windows";
    }
    readonly property int minimizeDuration: Math.max(100, Math.min(500, Math.round(SettingsData.windowMinimizeDuration ?? 220)))

    property var _dockIcons: ({})

    function reportDockIcon(outputName, appId, x, y) {
        const iconX = Math.round(x);
        const iconY = Math.round(y);
        if (!available || !outputName || !appId || isNaN(iconX) || isNaN(iconY))
            return;
        const key = outputName + "|" + appId;
        const previous = _dockIcons[key];
        if (previous && previous.x === iconX && previous.y === iconY)
            return;
        _dockIcons[key] = {
            output: outputName,
            appId: appId,
            x: iconX,
            y: iconY
        };
        dockIconDelay.restart();
    }

    Timer {
        id: dockIconDelay
        interval: 120
        onTriggered: root.backend.setDockIcons(Object.keys(root._dockIcons).sort().map(key => root._dockIcons[key]))
    }

    SettingCommand {
        name: "window animation"
        command: root.backend.windowAnimationCommand(root.minimizeStyle, root.minimizeDuration)
        startupDelay: 1200
        settleDelay: 150
    }
}

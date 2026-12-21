pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// [local patch] Liquid Glass (labwc): Settings slider bridge -> labwc-blur-set.
//
// Reads glass* values from SettingsData and applies compositor blur via
// ~/.local/bin/aorus-labwc-blur-set.py (writes <blur> in ~/.config/labwc/rc.xml
// and sends live IPC to labwc). No-op outside labwc.
Singleton {
    id: root

    readonly property var log: Log.scoped("LiquidGlassService")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string helper: home + "/.local/bin/aorus-labwc-blur-set.py"

    readonly property bool available: CompositorService.isLabwc
    // Referenced by DMSShell.qml so the singleton stays alive.
    readonly property bool active: available

    // Clamp ranges to match ThemeSurfacesTab sliders so stale settings.json
    // values cannot send invalid numbers to the compositor.
    readonly property real refraction: clamp(SettingsData.glassRefraction ?? 0.45, 0, 1)
    readonly property real thickness: clamp(SettingsData.glassThickness ?? 120, 0, 200)
    readonly property real bezel: clamp(SettingsData.glassBezel ?? 45, 0, 100)
    readonly property real ior: clamp(SettingsData.glassIOR ?? 2.8, 1, 4)
    readonly property real scaleRatio: clamp(SettingsData.glassScaleRatio ?? 1.0, 0, 2)
    readonly property real dispersion: clamp(SettingsData.glassDispersion ?? 0.015, 0, 1)
    readonly property real specular: clamp(SettingsData.glassSpecular ?? 0.4, 0, 1)
    readonly property real specularSaturation: clamp(SettingsData.glassSpecularSaturation ?? 1.15, 1, 8)
    readonly property real innerShadow: clamp(SettingsData.glassInnerShadow ?? 0.12, 0, 1)
    readonly property real innerShadowBlur: clamp(SettingsData.glassInnerShadowBlur ?? 20, 0, 128)
    readonly property real innerShadowSpread: clamp(SettingsData.glassInnerShadowSpread ?? -5, -64, 64)
    readonly property string innerShadowColor: normalizeColor(SettingsData.glassInnerShadowColor)
    readonly property string tint: normalizeColor(SettingsData.glassTint)
    readonly property real tintStrength: clamp(SettingsData.glassTintStrength ?? 0.0, 0, 1)
    readonly property real blurRadius: clamp(SettingsData.glassBlurRadius ?? 1.5, 0, 64)
    readonly property real passes: clamp(SettingsData.glassPasses ?? 1, 1, 4)
    readonly property real noise: clamp(SettingsData.glassNoise ?? 0, 0, 0.1)
    readonly property real saturation: clamp(SettingsData.glassSaturation ?? 1.05, 0.5, 2)
    readonly property bool edgeHighlights: SettingsData.glassEdgeHighlights ?? true
    readonly property string blurSource: SettingsData.glassBlurSource === "wallpaper" ? "wallpaper" : "backdrop"
    readonly property string surfaceMode: SettingsData.glassSurfaceMode ?? "theme"
    readonly property real windowOpacity: clamp(SettingsData.glassWindowOpacity ?? 0.80, 0.04, 1.0)
    readonly property bool clearGlass: SettingsData.glassClearMask ?? false
    readonly property real adaptiveTint: clamp(SettingsData.glassAdaptiveTint ?? 0.22, 0, 1)
    readonly property bool isLightMode: Theme.isLightMode ?? false
    readonly property bool adaptiveDarkenEnabled: SettingsData.glassAdaptiveDarkenEnabled ?? true
    readonly property real adaptiveDarken: (!isLightMode && adaptiveDarkenEnabled)
        ? clamp(SettingsData.glassAdaptiveDarken ?? 0.25, 0, 1)
        : 0.0
    readonly property real rimCrispness: clamp(SettingsData.glassRimCrispness ?? 0.0, 0, 1)
    readonly property real rimDynamic: clamp(SettingsData.glassRimDynamic ?? 0.0, 0, 1)
    readonly property real meniscus: clamp(SettingsData.glassMeniscus ?? 0.0, 0, 1)
    readonly property real topSheen: clamp(SettingsData.glassTopSheen ?? 0.0, 0, 1)
    readonly property real cornerRadius: clamp(SettingsData.glassCornerRadius ?? 0, 0, 64)
    readonly property bool blurEnabled: SettingsData.blurEnabled ?? true
    readonly property bool gtkBlurEnabled: SettingsData.glassGtkBlurEnabled ?? true
    readonly property string gtkBlurMode: SettingsData.glassGtkBlurMode ?? "chrome"
    readonly property real gtkWindowOpacity: clamp(SettingsData.glassGtkWindowOpacity ?? 0.78, 0.05, 1.0)
    readonly property real gtkHeaderOpacity: clamp(SettingsData.glassGtkHeaderOpacity ?? 0.80, 0.05, 1.0)
    readonly property real gtkSidebarOpacity: clamp(SettingsData.glassGtkSidebarOpacity ?? 0.80, 0.05, 1.0)
    readonly property real gtkSecondaryOpacity: clamp(SettingsData.glassGtkSecondaryOpacity ?? 0.83, 0.05, 1.0)
    readonly property bool gtkOpaqueWhenMaximized: SettingsData.glassGtkOpaqueWhenMaximized ?? false
    readonly property bool forceTransparency: SettingsData.compositorForceTransparency ?? false
    readonly property real forceOpacity: clamp(SettingsData.compositorForceOpacity ?? 0.88, 0.30, 1.0)
    readonly property bool skipMaximized: SettingsData.compositorForceSkipMaximized ?? false

    // Touch every setting so this binding re-evaluates on any change without
    // needing a dozen separate Connections.
    readonly property var values: ({
            blurEnabled: root.blurEnabled,
            refraction: root.refraction,
            thickness: root.thickness,
            bezel: root.bezel,
            ior: root.ior,
            scaleRatio: root.scaleRatio,
            dispersion: root.dispersion,
            specular: root.specular,
            specularSaturation: root.specularSaturation,
            innerShadow: root.innerShadow,
            innerShadowBlur: root.innerShadowBlur,
            innerShadowSpread: root.innerShadowSpread,
            innerShadowColor: root.innerShadowColor,
            tint: root.tint,
            tintStrength: root.tintStrength,
            radius: root.blurRadius,
            passes: root.passes,
            noise: root.noise,
            saturation: root.saturation,
            edgeHighlights: root.edgeHighlights,
            blurSource: root.blurSource,
            surfaceMode: root.surfaceMode,
            windowOpacity: root.windowOpacity,
            clearGlass: root.clearGlass,
            adaptiveTint: root.adaptiveTint,
            adaptiveDarken: root.adaptiveDarken,
            rimCrispness: root.rimCrispness,
            rimDynamic: root.rimDynamic,
            meniscus: root.meniscus,
            topSheen: root.topSheen,
            cornerRadius: root.cornerRadius,
            gtkBlurEnabled: root.gtkBlurEnabled,
            gtkBlurMode: root.gtkBlurMode,
            gtkWindowOpacity: root.gtkWindowOpacity,
            gtkHeaderOpacity: root.gtkHeaderOpacity,
            gtkSidebarOpacity: root.gtkSidebarOpacity,
            gtkSecondaryOpacity: root.gtkSecondaryOpacity,
            gtkOpaqueWhenMaximized: root.gtkOpaqueWhenMaximized,
            forceTransparency: root.forceTransparency,
            forceOpacity: root.forceOpacity,
            skipMaximized: root.skipMaximized
        })
    onValuesChanged: queueApply()

    // Last sent signature, to skip identical applies (e.g. clamped slider drags).
    property string lastSignature: ""
    property var pendingCommand: null

    function clamp(value, minimum, maximum) {
        return Math.max(minimum, Math.min(maximum, value));
    }

    function formatValue(value) {
        const rounded = Math.round(value * 1000) / 1000;
        return String(rounded);
    }

    // Compositor accepts only '#rrggbb'; normalize '#aarrggbb' or named colors
    // from older settings.json entries or the color picker.
    function normalizeColor(value) {
        const text = String(value ?? "").trim();
        if (/^#[0-9a-fA-F]{6}$/.test(text))
            return text.toLowerCase();
        if (/^[0-9a-fA-F]{6}$/.test(text))
            return "#" + text.toLowerCase();
        return "#ffffff";
    }

    function buildCommand() {
        const v = root.values;
        return [root.helper,
            "refraction=" + formatValue(v.refraction),
            "thickness=" + formatValue(v.thickness),
            "bezel=" + formatValue(v.bezel),
            "ior=" + formatValue(v.ior),
            "scaleRatio=" + formatValue(v.scaleRatio),
            "dispersion=" + formatValue(v.dispersion),
            "specular=" + formatValue(v.specular),
            "specularSaturation=" + formatValue(v.specularSaturation),
            "innerShadow=" + formatValue(v.innerShadow),
            "innerShadowBlur=" + formatValue(v.innerShadowBlur),
            "innerShadowSpread=" + formatValue(v.innerShadowSpread),
            "innerShadowColor=" + v.innerShadowColor,
            "tint=" + v.tint,
            "tintStrength=" + formatValue(v.tintStrength),
            "radius=" + formatValue(v.radius),
            "passes=" + formatValue(v.passes),
            "noise=" + formatValue(v.noise),
            "saturation=" + formatValue(v.saturation),
            "edgeHighlights=" + (v.edgeHighlights ? "yes" : "no"),
            "source=" + v.blurSource,
            "surfaceMode=" + v.surfaceMode,
            "windowOpacity=" + formatValue(v.windowOpacity),
            "clearGlass=" + (v.clearGlass ? "yes" : "no"),
            "adaptiveTint=" + formatValue(v.adaptiveTint),
            "adaptiveDarken=" + formatValue(v.adaptiveDarken),
            "rimCrispness=" + formatValue(v.rimCrispness),
            "rimDynamic=" + formatValue(v.rimDynamic),
            "meniscus=" + formatValue(v.meniscus),
            "topSheen=" + formatValue(v.topSheen),
            "cornerRadius=" + formatValue(v.cornerRadius),
            "strength=" + (v.blurEnabled ? "1" : "0"),
            "forceTransparency=" + (v.forceTransparency ? "yes" : "no"),
            "forceOpacity=" + formatValue(v.forceOpacity),
            "skipMaximized=" + (v.skipMaximized ? "yes" : "no"),
            "gtkEnabled=" + ((v.blurEnabled && v.gtkBlurEnabled) ? "true" : "false"),
            "gtkMode=" + v.gtkBlurMode,
            "gtkWindowOpacity=" + formatValue(v.gtkWindowOpacity),
            "gtkHeaderOpacity=" + formatValue(v.gtkHeaderOpacity),
            "gtkSidebarOpacity=" + formatValue(v.gtkSidebarOpacity),
            "gtkSecondaryOpacity=" + formatValue(v.gtkSecondaryOpacity),
            "gtkOpaqueWhenMaximized=" + (v.gtkOpaqueWhenMaximized ? "true" : "false")];
    }

    function applyNow() {
        debounceTimer.stop();
        if (!CompositorService.isLabwc) {
            // Never touch rc.xml for other compositors.
            pendingCommand = null;
            return;
        }
        const command = buildCommand();
        const signature = command.join(" ");
        if (signature === lastSignature)
            return;
        lastSignature = signature;
        if (blurProcess.running) {
            pendingCommand = command;
            return;
        }
        blurProcess.command = command;
        blurProcess.running = true;
    }

    function queueApply() {
        if (!CompositorService.isLabwc)
            return;
        debounceTimer.restart();
    }

    // Slider drags emit dozens of updates per second; throttle to ~180 ms.
    Timer {
        id: debounceTimer
        interval: 180
        repeat: false
        onTriggered: root.applyNow()
    }

    Timer {
        id: startupTimer
        interval: 600
        repeat: false
        onTriggered: root.applyNow()
    }

    Process {
        id: blurProcess
        running: false

        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.trim();
                if (message !== "")
                    root.log.warn("aorus-labwc-blur-set.py:", message);
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                root.log.warn("aorus-labwc-blur-set.py failed with code:", exitCode);
            if (root.pendingCommand !== null) {
                const next = root.pendingCommand;
                root.pendingCommand = null;
                // Defer one tick: wait until this process has fully exited before starting the next.
                Qt.callLater(() => {
                    blurProcess.command = next;
                    blurProcess.running = true;
                });
            }
        }
    }

    // labwc is detected asynchronously: send initial values once isLabwc turns true.
    onAvailableChanged: {
        if (available)
            startupTimer.restart();
    }

    Component.onCompleted: {
        if (CompositorService.isLabwc)
            startupTimer.start();
    }
}

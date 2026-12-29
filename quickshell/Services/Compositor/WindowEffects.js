.pragma library

// [argument, setting, fallback, minimum, maximum], in the order the effect helpers print them.
// Ranges repeat the settings sliders so a hand-edited settings.json cannot reach the compositor.
const SPECS = {
    rain: [
        ["enabled", "rainGlassEnabled", false],
        ["animate", "rainGlassAnimation", true],
        ["intensity", "rainGlassIntensity", 0.85, 0, 1],
        ["dropSize", "rainGlassDropSize", 13, 4, 36],
        ["dropSpeed", "rainGlassDropSpeed", 1, 0, 5],
        ["blurStrength", "rainGlassBlur", 0.58, 0, 1],
        ["outdoorRain", "rainOutdoorEnabled", false],
        ["windAngle", "rainWindAngle", 12, -35, 35]
    ],
    snow: [
        ["enabled", "snowGlassEnabled", false],
        ["animate", "snowAnimation", true],
        ["intensity", "snowIntensity", 0.75, 0, 1],
        ["flakeSize", "snowFlakeSize", 6, 2, 16],
        ["fallSpeed", "snowFallSpeed", 1, 0, 3],
        ["frostStrength", "snowFrostStrength", 0.65, 0, 1],
        ["snowCap", "snowCapEnabled", true],
        ["snowCapHeight", "snowCapHeight", 8, 2, 20],
        ["outdoorSnow", "snowOutdoorEnabled", false],
        ["windAngle", "snowWindAngle", 8, -35, 35]
    ],
    blur: [
        ["refraction", "glassRefraction", 0.45, 0, 1],
        ["thickness", "glassThickness", 120, 0, 200],
        ["bezel", "glassBezel", 45, 0, 100],
        ["ior", "glassIOR", 2.8, 1, 4],
        ["scaleRatio", "glassScaleRatio", 1, 0, 2],
        ["dispersion", "glassDispersion", 0.015, 0, 1],
        ["specular", "glassSpecular", 0.4, 0, 1],
        ["specularSaturation", "glassSpecularSaturation", 1.15, 1, 8],
        ["innerShadow", "glassInnerShadow", 0.12, 0, 1],
        ["innerShadowBlur", "glassInnerShadowBlur", 20, 0, 128],
        ["innerShadowSpread", "glassInnerShadowSpread", -5, -64, 64],
        ["innerShadowColor", "glassInnerShadowColor", "color"],
        ["tint", "glassTint", "color"],
        ["tintStrength", "glassTintStrength", 0, 0, 1],
        ["radius", "glassBlurRadius", 1.5, 0, 64],
        ["passes", "glassPasses", 1, 1, 4],
        ["noise", "glassNoise", 0, 0, 0.1],
        ["saturation", "glassSaturation", 1.05, 0.5, 2],
        ["edgeHighlights", "glassEdgeHighlights", true],
        ["source", "glassBlurSource", "backdrop"],
        ["surfaceMode", "glassSurfaceMode", "theme"],
        ["windowOpacity", "glassWindowOpacity", 0.8, 0.04, 1],
        ["clearGlass", "glassClearMask", false],
        ["adaptiveTint", "glassAdaptiveTint", 0.22, 0, 1],
        ["adaptiveDarken", "glassAdaptiveDarken", 0.25, 0, 1],
        ["rimCrispness", "glassRimCrispness", 0, 0, 1],
        ["rimDynamic", "glassRimDynamic", 0, 0, 1],
        ["meniscus", "glassMeniscus", 0, 0, 1],
        ["topSheen", "glassTopSheen", 0, 0, 1],
        ["cornerRadius", "glassCornerRadius", 0, 0, 64],
        ["strength", "blurEnabled", true],
        ["forceTransparency", "compositorForceTransparency", false],
        ["forceOpacity", "compositorForceOpacity", 0.88, 0.3, 1],
        ["skipMaximized", "compositorForceSkipMaximized", false],
        ["gtkEnabled", "glassGtkBlurEnabled", true],
        ["gtkMode", "glassGtkBlurMode", "chrome"],
        ["gtkWindowOpacity", "glassGtkWindowOpacity", 0.78, 0.05, 1],
        ["gtkHeaderOpacity", "glassGtkHeaderOpacity", 0.8, 0.05, 1],
        ["gtkSidebarOpacity", "glassGtkSidebarOpacity", 0.8, 0.05, 1],
        ["gtkSecondaryOpacity", "glassGtkSecondaryOpacity", 0.83, 0.05, 1],
        ["gtkOpaqueWhenMaximized", "glassGtkOpaqueWhenMaximized", false]
    ],
    paper: [
        ["enabled", "paperModeEnabled", false],
        ["shader", "paperCompositorShader", true],
        ["roughness", "paperTearRoughness", 5, 0, 12],
        ["grain", "paperGrain", 0.04, 0, 0.15],
        ["tape", "paperShowTape", true],
        ["exclude", "paperExcludedApps", "mpv,vlc,imv,steam,gamescope"]
    ]
};

function _color(value) {
    const match = String(value ?? "").trim().match(/^#?([0-9a-fA-F]{6})$/);
    return match ? "#" + match[1].toLowerCase() : "#ffffff";
}

function _value(spec, settings) {
    const [, key, fallback, minimum, maximum] = spec;
    if (fallback === "color")
        return _color(settings[key]);
    const value = settings[key] ?? fallback;
    return typeof fallback === "number" ? Math.max(minimum, Math.min(maximum, value)) : value;
}

function values(name, settings) {
    const result = {};
    for (const spec of SPECS[name])
        result[spec[0]] = _value(spec, settings);
    return result;
}

function _format(value) {
    if (typeof value === "boolean")
        return value ? "yes" : "no";
    return typeof value === "number" ? String(Math.round(value * 1000) / 1000) : String(value);
}

function args(name, settings, lightMode) {
    const resolved = values(name, settings);
    if (name === "paper") {
        resolved.shader = resolved.enabled && resolved.shader;
        resolved.exclude = String(resolved.exclude).trim();
    }
    if (name === "blur") {
        if (resolved.source !== "wallpaper")
            resolved.source = "backdrop";
        if (lightMode || !(settings.glassAdaptiveDarkenEnabled ?? true))
            resolved.adaptiveDarken = 0;
        // gtk-blur.conf takes true/false, rc.xml yes/no
        resolved.gtkEnabled = String(resolved.strength && resolved.gtkEnabled);
        resolved.gtkOpaqueWhenMaximized = String(resolved.gtkOpaqueWhenMaximized);
        resolved.strength = resolved.strength ? "1" : "0";
    }
    return SPECS[name].map(spec => spec[0] + "=" + _format(resolved[spec[0]]));
}

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

Column {
    id: root

    property var parentModal: null
    readonly property bool followsSurfaces: SettingsData.floatingWindowSyncGlobal ?? true
    readonly property bool borderEnabled: SettingsData.blurBorderEnabled ?? false
    readonly property bool layerOutlineEnabled: (SettingsData.blurLayerOutlineOpacity ?? 0) > 0
    readonly property string windowRadiusKey: CompositorService.supportsLayoutConfig ? CompositorService.configKey + "LayoutRadiusOverride" : ""

    width: parent?.width ?? 0
    spacing: Theme.spacingL

    Component.onCompleted: {
        BlurService.probe();
        CompositorService.refreshDmsWindowFloatingRule();
    }

    ConfigInclude {
        id: windowRulesInclude
        includeKind: "windowrules"
        procTag: "windowrules-include-theme"
        onFixed: {
            if (CompositorService.isMango)
                MangoService.reloadConfig();
            CompositorService.seedDmsWindowFloatingRule();
        }
    }

    readonly property var opacityTargets: {
        SettingsData.barConfigs;
        SettingsData.dockConfigs;
        const frameBarId = SettingsData.frameEnabled ? SettingsData.frameBarConfig?.id : undefined;
        const bars = SettingsData.barConfigs.filter(config => !SettingsData.isDotBarConfig(config)).map(config => ({
                    key: "bar:" + config.id,
                    kind: "bar",
                    id: config.id,
                    name: config.name || config.id,
                    enabled: config.enabled !== false,
                    override: config.followInterfaceStyle === false,
                    opacityMode: config.opacityMode ?? (config.followInterfaceStyle === false ? "override" : "default"),
                    transparency: config.transparency ?? 1,
                    frame: config.id === frameBarId
                }));
        const docks = SettingsData.dockConfigs.map(config => ({
                    key: "dock:" + config.id,
                    kind: "dock",
                    id: config.id,
                    name: config.name,
                    enabled: config.enabled !== false,
                    override: config.followInterfaceStyle === false,
                    opacityMode: config.opacityMode ?? (config.followInterfaceStyle === false ? "override" : "default"),
                    transparency: config.transparency ?? 1,
                    overlay: config.useOverlayLayer ?? false
                }));
        return bars.concat(docks);
    }

    function setOpacityOverride(target, patch) {
        if (target.kind === "bar") {
            SettingsData.updateBarConfig(target.id, patch);
            return;
        }
        SettingsData.updateDockConfig(target.id, patch);
    }

    function openSurfaceBorderColorPicker() {
        PopoutService.colorPickerModal.selectedColor = SettingsData.blurBorderCustomColor ?? "#ffffff";
        PopoutService.colorPickerModal.pickerTitle = I18n.tr("Surface Border Color");
        PopoutService.colorPickerModal.onColorSelectedCallback = function (color) {
            SettingsData.set("blurBorderCustomColor", color.toString());
        };
        PopoutService.colorPickerModal.open();
    }

    // [patch lokal] unified design style (adwaita | material | tahoe | paper)
    SettingsCard {
        tab: "theme"
        tags: ["design", "style", "ui", "adwaita", "gnome", "libadwaita", "material", "macos", "tahoe", "apple", "liquid", "glass", "paper", "scrapbook", "torn", "sketch", "surface"]
        title: I18n.tr("Design style")
        iconName: "layers"
        settingKey: "surfaceDesignStyle"

        SettingsRow {
            tab: "theme"
            tags: ["design", "style", "ui", "mode", "adwaita", "material", "macos", "tahoe", "paper", "scrapbook", "liquid", "glass"]
            settingKey: "designStyleMode"
            title: I18n.tr("UI style")
            subtitle: I18n.tr("Choose the visual design language for Settings and shell surfaces. Changes apply live.")
            body: Flow {
                width: parent.width
                spacing: Theme.spacingM

                Repeater {
                    model: [
                        {
                            "id": "adwaita",
                            "label": I18n.tr("Adwaita"),
                            "desc": I18n.tr("Flat boxed lists")
                        },
                        {
                            "id": "material",
                            "label": I18n.tr("Material"),
                            "desc": I18n.tr("Expressive M3")
                        },
                        {
                            "id": "tahoe",
                            "label": I18n.tr("Tahoe"),
                            "desc": I18n.tr("Liquid glass")
                        },
                        {
                            "id": "paper",
                            "label": I18n.tr("Paper"),
                            "desc": WindowEffectsService.paperAvailable ? I18n.tr("Tactile & shader") : I18n.tr("Shell UI only")
                        }
                    ]

                    SettingsStylePreview {
                        required property var modelData
                        styleId: modelData.id
                        text: modelData.label
                        description: modelData.desc
                        current: Theme.designStyle === modelData.id
                        onClicked: SettingsData.setDesignStyle(modelData.id)
                    }
                }
            }
        }

        SettingsNoteRow {
            visible: Theme.isPaper && !WindowEffectsService.paperAvailable
            noteIconName: "info"
            tint: SettingsMetrics.contentTextColor
            tintBackground: SettingsMetrics.controlSurface
            text: I18n.tr("Paper styling applies live to Settings and shell surfaces. Torn-paper window edges are not available on this compositor.")
        }

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["macos", "tahoe", "appearance", "clear", "tinted", "contrast"]
            settingKey: "macTahoeAppearance"
            visible: Theme.isTahoe
            text: I18n.tr("Glass appearance")
            description: I18n.tr("Clear keeps controls ultra-transparent. Tinted raises translucent fill contrast for readability over busy wallpapers.")
            model: [I18n.tr("Clear"), I18n.tr("Tinted")]
            values: ["clear", "tinted"]
            value: SettingsData.macTahoeAppearance ?? "clear"
            fallbackValue: "clear"
            onValueSelected: value => SettingsData.set("macTahoeAppearance", value)
        }

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["macos", "tahoe", "window", "sidebar", "vibrancy", "solid", "content"]
            settingKey: "macTahoeWindowStyle"
            visible: Theme.isTahoe
            text: I18n.tr("App window layout")
            description: I18n.tr("Sidebar vibrancy keeps app content panes solid and readable while the sidebar stays translucent glass. Full glass applies glass across the entire window.")
            model: [I18n.tr("Sidebar vibrancy"), I18n.tr("Full glass")]
            values: ["sidebar", "full_glass"]
            value: SettingsData.macTahoeWindowStyle ?? "sidebar"
            fallbackValue: "sidebar"
            onValueSelected: value => SettingsData.set("macTahoeWindowStyle", value)
        }

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["macos", "tahoe", "accent", "semantic", "tonal", "monochrome", "neutral"]
            settingKey: "macTahoeAccentStyle"
            visible: Theme.isTahoe
            text: I18n.tr("Control accent")
            description: I18n.tr("Semantic only keeps secondary buttons, tab tracks, and inactive tiles neutral glass, reserving accent color for active states and primary actions.")
            model: [I18n.tr("Semantic only"), I18n.tr("Tonal")]
            values: ["semantic", "tonal"]
            value: SettingsData.macTahoeAccentStyle ?? "semantic"
            fallbackValue: "semantic"
            onValueSelected: value => SettingsData.set("macTahoeAccentStyle", value)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["paper", "shader", "torn", "window", "wlroots"]
            settingKey: "paperCompositorShader"
            visible: WindowEffectsService.paperAvailable && Theme.isPaper
            text: I18n.tr("Compositor torn-paper edges")
            description: I18n.tr("Apply procedural torn-paper silhouette and subtle fiber grain to floating windows (disabled when maximized/fullscreen).")
            checked: SettingsData.paperCompositorShader ?? true
            onToggled: checked => SettingsData.set("paperCompositorShader", checked)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["paper", "tear", "roughness", "edge"]
            settingKey: "paperTearRoughness"
            visible: WindowEffectsService.paperAvailable && Theme.isPaper
            text: I18n.tr("Tear roughness")
            value: Math.round((SettingsData.paperTearRoughness ?? 5.0) * 10)
            minimum: 0
            maximum: 100
            decimals: 1
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("paperTearRoughness", value / 10)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["paper", "grain", "texture", "fiber"]
            settingKey: "paperGrain"
            visible: WindowEffectsService.paperAvailable && Theme.isPaper
            text: I18n.tr("Paper grain")
            value: Math.round((SettingsData.paperGrain ?? 0.04) * 1000)
            minimum: 0
            maximum: 120
            decimals: 3
            onSliderValueChanged: value => SettingsData.set("paperGrain", value / 1000)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["paper", "tape", "washi", "sticker"]
            settingKey: "paperShowTape"
            visible: Theme.isPaper
            text: I18n.tr("Show washi masking tape")
            description: I18n.tr("Render translucent masking tape on paper widgets and cards.")
            checked: SettingsData.paperShowTape ?? true
            onToggled: checked => SettingsData.set("paperShowTape", checked)
        }
    }

    SettingsCard {
        tab: "theme"
        title: I18n.tr("Appearance")
        settingKey: "surfaceAppearance"
        visible: !Theme.isTahoe

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["style", "classic", "expressive", "pill", "round", "shape", "morph", "corners", "buttons"]
            settingKey: "interfaceStyle"
            visible: Theme.isMaterial
            text: I18n.tr("Style")
            model: [I18n.tr("Expressive"), I18n.tr("Classic", "interface style option with one corner radius on controls and no shape change on press")]
            values: ["expressive", "classic"]
            value: SettingsData.interfaceStyle
            fallbackValue: "expressive"
            onValueSelected: value => SettingsData.set("interfaceStyle", value)
        }

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["density", "compact", "dense", "spacious", "comfortable", "spacing", "padding", "rows", "menus", "control center", "bar", "dock", "island", "frame", "size"]
            settingKey: "density"
            text: I18n.tr("Interface density", "interface density setting label")
            model: [I18n.tr("Spacious", "interface density option with the most room between items"), I18n.tr("Comfortable", "interface density option with the default spacing"), I18n.tr("Compact", "interface density option fitting the most items on screen"), I18n.tr("Dense", "interface density option denser than compact for small text and tight rows")]
            values: ["spacious", "comfortable", "compact", "dense"]
            value: SettingsData.density
            fallbackValue: "comfortable"
            onValueSelected: value => SettingsData.set("density", value)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["classic", "divider", "dividers", "lines", "rows", "sections", "sidebar", "outline"]
            settingKey: "sectionDividerOpacity"
            visible: Theme.isMaterial && SettingsData.interfaceStyle === "classic"
            text: I18n.tr("Section dividers", "classic interface style: strength of the lines between rows of a settings section")
            minimumLabel: I18n.tr("Off")
            minimum: 0
            maximum: 40
            unit: "%"
            step: 1
            value: Math.round((SettingsData.sectionDividerOpacity ?? 0) * 100)
            onSliderValueChanged: newValue => SettingsData.set("sectionDividerOpacity", newValue / 100)
        }
    }

    SettingsCard {
        tab: "theme"
        tags: ["surface", "popup", "transparency", "opacity", "modal", "corner", "radius", "blur", "background", "glass", "frosted", "shadow", "elevation", "foreground", "layers"]
        title: I18n.tr("Surfaces", "plural noun, settings title, shell surfaces like popouts and modals")
        settingKey: "surfaceStyling"

        SettingsSliderRow {
            tab: "theme"
            tags: ["surface", "popup", "transparency", "opacity", "modal"]
            settingKey: "popupTransparency"
            visible: false
            text: I18n.tr("Opacity")
            value: Math.round(SettingsData.popupTransparency * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            onSliderValueChanged: newValue => SettingsData.set("popupTransparency", newValue / 100)
        }

        SettingsToggleSliderRow {
            tab: "theme"
            tags: ["foreground", "layers", "opacity", "transparency", "contrast", "cards", "surface", "blur", "glass", "frosted"]
            settingKey: "blurForegroundLayers"
            visible: !((SettingsData.macTahoeUiEnabled ?? false) && !(SettingsData.paperModeEnabled ?? false))
            valueKeys: ["foregroundLayerTransparency"]
            text: I18n.tr("Foreground layers")
            checked: SettingsData.blurForegroundLayers ?? true
            value: Math.round((SettingsData.foregroundLayerTransparency ?? 1.0) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            onToggled: checked => SettingsData.set("blurForegroundLayers", checked)
            onSliderValueChanged: newValue => SettingsData.set("foregroundLayerTransparency", newValue / 100)
        }

        SettingsToggleSliderRow {
            tab: "theme"
            tags: ["foreground", "layers", "outline", "border", "opacity", "cards", "pills", "widgets", "notifications", "control center"]
            settingKey: "blurLayerOutline"
            visible: !((SettingsData.macTahoeUiEnabled ?? false) && !(SettingsData.paperModeEnabled ?? false))
            text: I18n.tr("Layer outline")
            description: I18n.tr("Faint edge on cards, pills and widgets", "surface layer outline toggle description")
            checked: root.layerOutlineEnabled
            value: Math.round((SettingsData.blurLayerOutlineOpacity ?? 0) * 100)
            minimum: 1
            maximum: 40
            unit: "%"
            onToggled: checked => SettingsData.set("blurLayerOutlineOpacity", checked ? 0.12 : 0)
            onSliderValueChanged: newValue => SettingsData.set("blurLayerOutlineOpacity", newValue / 100)
        }

        SettingsToggleSliderRow {
            tab: "theme"
            tags: ["surface", "popup", "modal", "border", "outline", "edge", "color", "opacity"]
            settingKey: "blurBorderEnabled"
            accessoryKeys: ["blurBorderColor", "blurBorderCustomColor"]
            valueKeys: ["blurBorderOpacity"]
            text: I18n.tr("Border")
            description: I18n.tr("Edge around popups and modals", "surface border toggle description")
            checked: root.borderEnabled
            value: Math.round((SettingsData.blurBorderOpacity ?? 0.35) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            onToggled: checked => SettingsData.set("blurBorderEnabled", checked)
            onSliderValueChanged: newValue => SettingsData.set("blurBorderOpacity", newValue / 100)

            accessory: DDropdown {
                id: borderColorMenu
                visible: root.borderEnabled
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Border color")
                showLabel: false
                downKeyOpens: false
                triggerHeight: Theme.switchTrackHeight
                alignPopupRight: !I18n.isRtl
                options: [I18n.tr("Outline", "surface border color"), I18n.tr("Primary", "surface border color"), I18n.tr("Secondary", "surface border color"), I18n.tr("Text Color", "surface border color"), I18n.tr("Custom", "surface border color")]
                optionColorMap: ({
                        [I18n.tr("Outline", "surface border color")]: Theme.outline,
                        [I18n.tr("Primary", "surface border color")]: Theme.primary,
                        [I18n.tr("Secondary", "surface border color")]: Theme.secondary,
                        [I18n.tr("Text Color", "surface border color")]: Theme.surfaceText,
                        [I18n.tr("Custom", "surface border color")]: SettingsData.blurBorderCustomColor ?? "#ffffff"
                    })
                currentValue: {
                    switch (SettingsData.blurBorderColor) {
                    case "primary":
                        return I18n.tr("Primary", "surface border color");
                    case "secondary":
                        return I18n.tr("Secondary", "surface border color");
                    case "surfaceText":
                        return I18n.tr("Text Color", "surface border color");
                    case "custom":
                        return I18n.tr("Custom", "surface border color");
                    default:
                        return I18n.tr("Outline", "surface border color");
                    }
                }
                onValueChanged: value => {
                    switch (value) {
                    case I18n.tr("Primary", "surface border color"):
                        SettingsData.set("blurBorderColor", "primary");
                        return;
                    case I18n.tr("Secondary", "surface border color"):
                        SettingsData.set("blurBorderColor", "secondary");
                        return;
                    case I18n.tr("Text Color", "surface border color"):
                        SettingsData.set("blurBorderColor", "surfaceText");
                        return;
                    case I18n.tr("Custom", "surface border color"):
                        SettingsData.set("blurBorderColor", "custom");
                        root.openSurfaceBorderColorPicker();
                        return;
                    }
                    SettingsData.set("blurBorderColor", "outline");
                }
            }
        }

        SettingsControlledBy {
            visible: SettingsData.connectedFrameModeActive && root.borderEnabled
            parentModal: root.parentModal
            section: "frameBorder"
            settingLabel: I18n.tr("Border")
            reason: I18n.tr("Managed by Frame in Connected Mode")
        }

        SettingsSplitRow {
            tab: "theme"
            tags: ["elevation", "shadow", "lift", "m3", "material"]
            settingKey: "m3ElevationLink"
            title: I18n.tr("Shadows")
            subtitle: SettingsTabs.page("surface_shadows")?.hint ?? ""
            resetKeys: ["m3ElevationEnabled"]
            checked: SettingsData.m3ElevationEnabled ?? true
            onNavigated: keyboard => root.parentModal?.navigateTo("surface_shadows", keyboard)
            onToggled: checked => SettingsData.set("m3ElevationEnabled", checked)
        }
    }

    // [patch lokal] snow glass
    SettingsCard {
        tab: "theme"
        tags: ["snow", "frost", "winter", "ice", "glass", "overlay", "cap"]
        title: I18n.tr("Snow & Frost Glass")
        iconName: "ac_unit"
        settingKey: "surfaceSnowGlass"
        visible: WindowEffectsService.snowAvailable

        SettingsToggleRow {
            tab: "theme"
            tags: ["snow", "frost", "glass", "enable", "winter", "style"]
            settingKey: "snowGlassEnabled"
            text: I18n.tr("Enable Snow & Frost Glass")
            description: I18n.tr("Render icy frost crystals on glass/window edges and snow accumulation along top edges.")
            checked: SettingsData.snowGlassEnabled ?? false
            onToggled: checked => SettingsData.set("snowGlassEnabled", checked)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["snow", "outdoor", "wallpaper", "falling", "ambient"]
            settingKey: "snowOutdoorEnabled"
            text: I18n.tr("Outdoor snow (wallpaper)")
            description: I18n.tr("Render 3-layer parallax falling snowflakes on the desktop wallpaper behind windows.")
            checked: SettingsData.snowOutdoorEnabled ?? false
            onToggled: checked => SettingsData.set("snowOutdoorEnabled", checked)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["snow", "overlay", "foreground", "falling", "click-through"]
            settingKey: "snowOverlayEnabled"
            text: I18n.tr("Falling snow overlay (above windows)")
            description: I18n.tr("Float gentle click-through snowflakes over the whole screen above windows and panels.")
            checked: SettingsData.snowOverlayEnabled ?? false
            onToggled: checked => SettingsData.set("snowOverlayEnabled", checked)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["snow", "hide", "pill", "button", "overlay"]
            settingKey: "snowShowHidePill"
            text: I18n.tr("Show 'Hide snow' pill")
            description: I18n.tr("Show a compact floating button at the bottom-right to quickly dismiss snow effects.")
            checked: SettingsData.snowShowHidePill ?? true
            enabled: SettingsData.snowOverlayEnabled ?? false
            onToggled: checked => SettingsData.set("snowShowHidePill", checked)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["snow", "cap", "pile", "drift", "edge", "window"]
            settingKey: "snowCapEnabled"
            text: I18n.tr("Top-edge snow accumulation")
            description: I18n.tr("Pile soft organic snowdrifts along the top edge of windows and blurred glass surfaces.")
            checked: SettingsData.snowCapEnabled ?? true
            enabled: SettingsData.snowGlassEnabled ?? false
            onToggled: checked => SettingsData.set("snowCapEnabled", checked)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["snow", "cap", "height", "pile", "drift"]
            settingKey: "snowCapHeight"
            text: I18n.tr("Snow pile height")
            value: Math.round(SettingsData.snowCapHeight ?? 8)
            minimum: 3
            maximum: 18
            unit: "px"
            enabled: (SettingsData.snowGlassEnabled ?? false) && (SettingsData.snowCapEnabled ?? true)
            onSliderValueChanged: value => SettingsData.set("snowCapHeight", value)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["snow", "frost", "ice", "rime", "corner", "crystal"]
            settingKey: "snowFrostStrength"
            text: I18n.tr("Edge frost crystals")
            value: Math.round((SettingsData.snowFrostStrength ?? 0.65) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            enabled: SettingsData.snowGlassEnabled ?? false
            onSliderValueChanged: value => SettingsData.set("snowFrostStrength", value / 100)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["snow", "animation", "motion"]
            settingKey: "snowAnimation"
            text: I18n.tr("Animation")
            description: I18n.tr("Animate falling snowflakes in real time on wallpaper, glass, and overlay.")
            checked: SettingsData.snowAnimation ?? true
            enabled: (SettingsData.snowGlassEnabled ?? false) || (SettingsData.snowOutdoorEnabled ?? false) || (SettingsData.snowOverlayEnabled ?? false)
            onToggled: checked => SettingsData.set("snowAnimation", checked)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["snow", "intensity", "density", "flakes"]
            settingKey: "snowIntensity"
            text: I18n.tr("Snow intensity")
            value: Math.round((SettingsData.snowIntensity ?? 0.75) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            enabled: (SettingsData.snowGlassEnabled ?? false) || (SettingsData.snowOutdoorEnabled ?? false) || (SettingsData.snowOverlayEnabled ?? false)
            onSliderValueChanged: value => SettingsData.set("snowIntensity", value / 100)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["snow", "flake", "size", "scale"]
            settingKey: "snowFlakeSize"
            text: I18n.tr("Snowflake size")
            value: Math.round(SettingsData.snowFlakeSize ?? 6)
            minimum: 2
            maximum: 14
            unit: "px"
            enabled: (SettingsData.snowOutdoorEnabled ?? false) || (SettingsData.snowOverlayEnabled ?? false)
            onSliderValueChanged: value => SettingsData.set("snowFlakeSize", value)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["snow", "fall", "speed", "velocity"]
            settingKey: "snowFallSpeed"
            text: I18n.tr("Fall speed")
            value: Math.round((SettingsData.snowFallSpeed ?? 1.0) * 100)
            minimum: 20
            maximum: 250
            step: 5
            unit: "%"
            enabled: ((SettingsData.snowOutdoorEnabled ?? false) || (SettingsData.snowOverlayEnabled ?? false)) && (SettingsData.snowAnimation ?? true)
            onSliderValueChanged: value => SettingsData.set("snowFallSpeed", value / 100)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["snow", "wind", "angle", "slant"]
            settingKey: "snowWindAngle"
            text: I18n.tr("Wind angle")
            value: Math.round(SettingsData.snowWindAngle ?? 8)
            minimum: -30
            maximum: 30
            unit: "°"
            enabled: (SettingsData.snowOutdoorEnabled ?? false) || (SettingsData.snowOverlayEnabled ?? false)
            onSliderValueChanged: value => SettingsData.set("snowWindAngle", value)
        }
    }

    // [patch lokal] rain glass
    SettingsCard {
        tab: "theme"
        tags: ["rain", "glass", "raindrop", "water", "blur", "outdoor", "wind"]
        title: I18n.tr("Rain Glass")
        iconName: "water_drop"
        settingKey: "surfaceRainGlass"
        visible: WindowEffectsService.rainAvailable

        SettingsToggleRow {
            tab: "theme"
            tags: ["rain", "glass", "enable", "raindrop", "style"]
            settingKey: "rainGlassEnabled"
            text: I18n.tr("Enable Rain Glass")
            description: I18n.tr("Render raindrops clinging and sliding down glass surfaces with backdrop refraction.")
            checked: SettingsData.rainGlassEnabled ?? false
            onToggled: checked => SettingsData.set("rainGlassEnabled", checked)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["rain", "outdoor", "wallpaper", "falling", "streaks", "ambient"]
            settingKey: "rainOutdoorEnabled"
            text: I18n.tr("Outdoor rain (wallpaper)")
            description: I18n.tr("Render 3-layer parallax falling rain on the desktop wallpaper behind windows and glass surfaces.")
            checked: SettingsData.rainOutdoorEnabled ?? false
            onToggled: checked => SettingsData.set("rainOutdoorEnabled", checked)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["rain", "wind", "angle", "slant", "outdoor"]
            settingKey: "rainWindAngle"
            text: I18n.tr("Wind angle")
            value: Math.round(SettingsData.rainWindAngle ?? 12)
            minimum: -30
            maximum: 30
            unit: "°"
            enabled: SettingsData.rainOutdoorEnabled ?? false
            onSliderValueChanged: value => SettingsData.set("rainWindAngle", value)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["rain", "glass", "animation", "motion"]
            settingKey: "rainGlassAnimation"
            text: I18n.tr("Animation")
            description: I18n.tr("Animate raindrops sliding down the glass and falling outdoors in real time.")
            checked: SettingsData.rainGlassAnimation ?? true
            enabled: (SettingsData.rainGlassEnabled ?? false) || (SettingsData.rainOutdoorEnabled ?? false)
            onToggled: checked => SettingsData.set("rainGlassAnimation", checked)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["rain", "intensity", "density", "drops"]
            settingKey: "rainGlassIntensity"
            text: I18n.tr("Rain intensity")
            value: Math.round((SettingsData.rainGlassIntensity ?? 0.85) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            enabled: (SettingsData.rainGlassEnabled ?? false) || (SettingsData.rainOutdoorEnabled ?? false)
            onSliderValueChanged: value => SettingsData.set("rainGlassIntensity", value / 100)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["rain", "drop", "size", "scale"]
            settingKey: "rainGlassDropSize"
            text: I18n.tr("Drop size")
            value: Math.round(SettingsData.rainGlassDropSize ?? 13)
            minimum: 6
            maximum: 24
            unit: "px"
            enabled: SettingsData.rainGlassEnabled ?? false
            onSliderValueChanged: value => SettingsData.set("rainGlassDropSize", value)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["rain", "drop", "speed", "velocity"]
            settingKey: "rainGlassDropSpeed"
            text: I18n.tr("Drop speed")
            value: Math.round((SettingsData.rainGlassDropSpeed ?? 1.0) * 100)
            minimum: 25
            maximum: 300
            step: 5
            unit: "%"
            enabled: ((SettingsData.rainGlassEnabled ?? false) || (SettingsData.rainOutdoorEnabled ?? false)) && (SettingsData.rainGlassAnimation ?? true)
            onSliderValueChanged: value => SettingsData.set("rainGlassDropSpeed", value / 100)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["rain", "blur", "frost", "fog"]
            settingKey: "rainGlassBlur"
            text: I18n.tr("Rain glass blur")
            value: Math.round((SettingsData.rainGlassBlur ?? 0.58) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            enabled: SettingsData.rainGlassEnabled ?? false
            onSliderValueChanged: value => SettingsData.set("rainGlassBlur", value / 100)
        }
    }

    // [patch lokal] liquid glass
    SettingsCard {
        tab: "theme"
        tags: ["background", "effect", "blur", "glass", "liquid", "frosted", "refraction", "bezel", "specular", "transparency", "gtk", "ssd", "titlebar", "window", "opacity", "nautilus", "force", "compositor"]
        title: I18n.tr("Background Effect")
        iconName: "blur_on"
        settingKey: "surfaceBackgroundEffect"
        visible: BlurService.available || BlurService.probed

        SettingsNoteRow {
            visible: SettingsData.paperModeEnabled ?? false
            noteIconName: "info"
            tint: Theme.surfaceVariantText
            tintBackground: Theme.surfaceVariantAlpha
            text: I18n.tr("Background effects are disabled while Paper design style is active.")
        }

        // [bg-effect] blur rows begin
        SettingsToggleSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false)
            tab: "theme"
            tags: ["blur", "background", "transparency", "glass", "frosted", "strength", "radius", "size", "passes", "reach"]
            settingKey: "blurEnabled"
            valueKeys: ["blurStrength"]
            text: I18n.tr("Background blur")
            visible: BlurService.available
            sliderVisible: BlurService.strengthConfigurable
            checked: SettingsData.blurEnabled ?? false
            value: BlurService.strength
            minimum: 16
            maximum: 160
            unit: "px"
            onToggled: checked => {
                SettingsData.set("blurEnabled", checked);
                if (!checked || SettingsData.blurBorderSeeded)
                    return;
                SettingsData.set("blurBorderSeeded", true);
                SettingsData.set("blurBorderEnabled", true);
                SettingsSearchService.navigateToSection("blurBorderEnabled");
            }
            onSliderValueChanged: newValue => SettingsData.set("blurStrength", newValue)
        }

        SettingsNoteRow {
            visible: BlurService.probed && !BlurService.available
            noteIconName: "info"
            tint: Theme.surfaceVariantText
            tintBackground: Theme.surfaceVariantAlpha
            text: I18n.tr("Your compositor does not support ext-background blur")
        }

        SettingsNavRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            tab: "theme"
            tags: ["blur", "xray", "compositor", "layout"]
            settingKey: "blurXrayLink"
            visible: BlurService.available && (CompositorService.isNiri || CompositorService.isHyprland)
            title: I18n.tr("Xray options are in Compositor → Layout")
            onClicked: keyboard => root.parentModal?.navigateTo("compositor_layout", keyboard)
        }
        // [bg-effect] blur rows end

        SettingsDropdownRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            id: glassPresetRow
            tab: "theme"
            tags: ["preset", "style", "frosted", "acrylic", "mica", "crystal", "smoked", "lite", "liquid", "glass", "theme", "tahoe"]
            settingKey: "glassPreset"
            text: I18n.tr("Preset")
            description: I18n.tr("Apply a full set of glass parameters at once. Changing any slider below switches this to Custom.")
            readonly property var presets: ({
                tahoe: ({glassRefraction: 0.9, glassThickness: 52, glassBezel: 28, glassIOR: 1.5, glassScaleRatio: 1, glassDispersion: 0.1, glassSpecular: 0.62, glassSpecularSaturation: 2.2, glassInnerShadow: 0.0, glassInnerShadowBlur: 16, glassInnerShadowSpread: -4, glassInnerShadowColor: "#ffffff", glassTint: "#ffffff", glassTintStrength: 0.06, glassBlurRadius: 12, glassPasses: 2, glassNoise: 0.006, glassSaturation: 1.38, glassEdgeHighlights: true, glassSurfaceMode: "clear", popupTransparency: 0.07, glassWindowOpacity: 0.15, glassClearMask: true, glassAdaptiveTint: 0.7, glassRimCrispness: 0.5, glassRimDynamic: 0.95, glassMeniscus: 0.15, glassTopSheen: 0.65, glassCornerRadius: 16}),
                liquid: ({glassRefraction: 1, glassThickness: 120, glassBezel: 45, glassIOR: 2.8, glassScaleRatio: 1, glassDispersion: 0.08, glassSpecular: 0.4, glassSpecularSaturation: 3, glassInnerShadow: 0.12, glassInnerShadowBlur: 20, glassInnerShadowSpread: -5, glassInnerShadowColor: "#ffffff", glassTint: "#ffffff", glassTintStrength: 0.06, glassBlurRadius: 1.5, glassPasses: 1, glassNoise: 0, glassSaturation: 1, glassEdgeHighlights: false, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0}),
                frosted: ({glassRefraction: 0, glassThickness: 16, glassBezel: 20, glassIOR: 1.5, glassScaleRatio: 1, glassDispersion: 0, glassSpecular: 0.1, glassSpecularSaturation: 1.5, glassInnerShadow: 0.05, glassInnerShadowBlur: 20, glassInnerShadowSpread: -5, glassInnerShadowColor: "#ffffff", glassTint: "#ffffff", glassTintStrength: 0.1, glassBlurRadius: 16, glassPasses: 2, glassNoise: 0.015, glassSaturation: 1.05, glassEdgeHighlights: true, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0}),
                acrylic: ({glassRefraction: 0, glassThickness: 16, glassBezel: 20, glassIOR: 1.5, glassScaleRatio: 1, glassDispersion: 0, glassSpecular: 0, glassSpecularSaturation: 1, glassInnerShadow: 0.08, glassInnerShadowBlur: 20, glassInnerShadowSpread: -5, glassInnerShadowColor: "#ffffff", glassTint: "#ffffff", glassTintStrength: 0.15, glassBlurRadius: 24, glassPasses: 2, glassNoise: 0.04, glassSaturation: 1.3, glassEdgeHighlights: false, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0}),
                mica: ({glassRefraction: 0, glassThickness: 16, glassBezel: 20, glassIOR: 1.5, glassScaleRatio: 1, glassDispersion: 0, glassSpecular: 0, glassSpecularSaturation: 1, glassInnerShadow: 0, glassInnerShadowBlur: 20, glassInnerShadowSpread: -5, glassInnerShadowColor: "#ffffff", glassTint: "#202020", glassTintStrength: 0.7, glassBlurRadius: 40, glassPasses: 3, glassNoise: 0.01, glassSaturation: 1.4, glassEdgeHighlights: false, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0}),
                crystal: ({glassRefraction: 1, glassThickness: 160, glassBezel: 60, glassIOR: 3.2, glassScaleRatio: 1.2, glassDispersion: 0.22, glassSpecular: 0.65, glassSpecularSaturation: 4, glassInnerShadow: 0.18, glassInnerShadowBlur: 24, glassInnerShadowSpread: -6, glassInnerShadowColor: "#ffffff", glassTint: "#e8f4ff", glassTintStrength: 0.03, glassBlurRadius: 0.5, glassPasses: 1, glassNoise: 0, glassSaturation: 1.15, glassEdgeHighlights: false, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0}),
                smoked: ({glassRefraction: 0.5, glassThickness: 80, glassBezel: 35, glassIOR: 2.2, glassScaleRatio: 1, glassDispersion: 0.04, glassSpecular: 0.2, glassSpecularSaturation: 2, glassInnerShadow: 0.25, glassInnerShadowBlur: 24, glassInnerShadowSpread: -4, glassInnerShadowColor: "#000000", glassTint: "#0a0c14", glassTintStrength: 0.35, glassBlurRadius: 12, glassPasses: 2, glassNoise: 0.02, glassSaturation: 0.9, glassEdgeHighlights: false, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0}),
                lite: ({glassRefraction: 0, glassThickness: 16, glassBezel: 20, glassIOR: 1.5, glassScaleRatio: 1, glassDispersion: 0, glassSpecular: 0, glassSpecularSaturation: 1, glassInnerShadow: 0, glassInnerShadowBlur: 20, glassInnerShadowSpread: -5, glassInnerShadowColor: "#ffffff", glassTint: "#ffffff", glassTintStrength: 0.05, glassBlurRadius: 8, glassPasses: 1, glassNoise: 0, glassSaturation: 1, glassEdgeHighlights: false, glassSurfaceMode: "theme", popupTransparency: 0.92, glassWindowOpacity: 0.8, glassClearMask: false, glassAdaptiveTint: 0, glassRimCrispness: 0, glassRimDynamic: 0, glassMeniscus: 0, glassTopSheen: 0, glassCornerRadius: 0})
            })
            readonly property var presetEntries: [
                { "id": "tahoe", "label": I18n.tr("Tahoe Clear") },
                { "id": "liquid", "label": I18n.tr("Liquid Glass") },
                { "id": "frosted", "label": I18n.tr("Frosted") },
                { "id": "acrylic", "label": I18n.tr("Acrylic") },
                { "id": "mica", "label": I18n.tr("Mica") },
                { "id": "crystal", "label": I18n.tr("Crystal") },
                { "id": "smoked", "label": I18n.tr("Smoked") },
                { "id": "lite", "label": I18n.tr("Lite") },
                { "id": "custom", "label": I18n.tr("Custom") }
            ]

            function near(a, b) {
                if (typeof b === "number")
                    return typeof a === "number" && Math.abs(a - b) < 0.0005;
                if (typeof b === "string")
                    return String(a).toLowerCase() === b;
                return a === b;
            }

            function currentPreset() {
                for (const id in presets) {
                    const set = presets[id];
                    let same = true;
                    for (const key in set) {
                        if (!near(SettingsData[key], set[key])) {
                            same = false;
                            break;
                        }
                    }
                    if (same)
                        return id;
                }
                return "custom";
            }

            options: presetEntries.map(e => e.label)
            currentValue: {
                const activeId = currentPreset();
                const found = presetEntries.find(e => e.id === activeId);
                return found ? found.label : I18n.tr("Custom");
            }
            onValueChanged: value => {
                const found = presetEntries.find(e => e.label === value);
                if (!found)
                    return;
                const set = presets[found.id];
                if (!set)
                    return;
                for (const key in set)
                    SettingsData.set(key, set[key]);
            }
        }

        SettingsButtonGroupRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["blur", "source", "wallpaper", "mica", "backdrop", "window"]
            settingKey: "glassBlurSource"
            text: I18n.tr("Blur source")
            description: I18n.tr("Wallpaper only: blur only the wallpaper (like Windows 11 Mica, lower GPU usage). Behind window: blur live contents behind panels and windows.")
            model: [I18n.tr("Wallpaper only"), I18n.tr("Behind window")]
            values: ["wallpaper", "backdrop"]
            value: SettingsData.glassBlurSource ?? "backdrop"
            fallbackValue: "backdrop"
            onValueSelected: value => SettingsData.set("glassBlurSource", value)
        }

        SettingsButtonGroupRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["glass", "surface", "clear", "neutral", "theme", "transparent", "tahoe", "matugen"]
            settingKey: "glassSurfaceMode"
            text: I18n.tr("Glass surface style")
            description: I18n.tr("Theme: uses Matugen/theme surface colors. Neutral/Clear: neutral glass base color without theme tinting (opacity still follows each surface's own slider).")
            model: [I18n.tr("Theme"), I18n.tr("Neutral"), I18n.tr("Clear")]
            values: ["theme", "neutral", "clear"]
            value: SettingsData.glassSurfaceMode ?? "theme"
            fallbackValue: "theme"
            onValueSelected: value => SettingsData.set("glassSurfaceMode", value)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["glass", "window", "ssd", "titlebar", "dfiles", "settings", "opacity", "transparent", "tahoe"]
            settingKey: "glassWindowOpacity"
            text: I18n.tr("Window & SSD titlebar opacity")
            value: Math.round((SettingsData.glassWindowOpacity ?? 0.80) * 100)
            minimum: 4
            maximum: 100
            unit: "%"
            onSliderValueChanged: value => SettingsData.set("glassWindowOpacity", value / 100)
        }

        SettingsToggleRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["clear", "mask", "alpha", "transparent", "tahoe", "glass"]
            settingKey: "glassClearMask"
            text: I18n.tr("Clear glass mask")
            description: I18n.tr("Keep 100% compositor glass coverage on low-alpha transparent surfaces.")
            checked: SettingsData.glassClearMask ?? false
            onToggled: checked => SettingsData.set("glassClearMask", checked)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["adaptive", "tint", "luminance", "contrast", "tahoe"]
            settingKey: "glassAdaptiveTint"
            text: I18n.tr("Adaptive tint")
            value: Math.round((SettingsData.glassAdaptiveTint ?? 0.22) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassAdaptiveTint", value / 100)
        }

        SettingsToggleRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["adaptive", "darken", "luminance", "clamp", "smoky", "contrast", "readability", "dark", "tahoe"]
            settingKey: "glassAdaptiveDarkenEnabled"
            text: I18n.tr("Adaptive luminance clamping")
            description: I18n.tr("Smoothly darken glass over bright backgrounds in Dark Mode so light text stays readable (auto-disabled in Light Mode).")
            checked: SettingsData.glassAdaptiveDarkenEnabled ?? true
            onToggled: checked => SettingsData.set("glassAdaptiveDarkenEnabled", checked)
        }

        SettingsSliderRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["adaptive", "darken", "luminance", "clamp", "smoky", "contrast", "readability", "tahoe"]
            settingKey: "glassAdaptiveDarken"
            text: I18n.tr("Adaptive darkening strength")
            value: Math.round((SettingsData.glassAdaptiveDarken ?? 0.25) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassAdaptiveDarkenEnabled ?? true)
            onSliderValueChanged: value => SettingsData.set("glassAdaptiveDarken", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["rim", "crisp", "sharp", "refraction", "bezel", "tahoe"]
            settingKey: "glassRimCrispness"
            text: I18n.tr("Rim crispness")
            value: Math.round((SettingsData.glassRimCrispness ?? 0.0) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassRimCrispness", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["rim", "dynamic", "specular", "edge", "light", "tahoe"]
            settingKey: "glassRimDynamic"
            text: I18n.tr("Dynamic rim light")
            value: Math.round((SettingsData.glassRimDynamic ?? 0.0) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassRimDynamic", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["meniscus", "liquid", "bezel", "highlight", "tahoe"]
            settingKey: "glassMeniscus"
            text: I18n.tr("Meniscus highlight")
            value: Math.round((SettingsData.glassMeniscus ?? 0.0) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassMeniscus", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["sheen", "top", "gloss", "light", "tahoe"]
            settingKey: "glassTopSheen"
            text: I18n.tr("Top sheen")
            value: Math.round((SettingsData.glassTopSheen ?? 0.0) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassTopSheen", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["corner", "radius", "rounded", "sdf", "bezel", "tahoe"]
            settingKey: "glassCornerRadius"
            text: I18n.tr("Lens corner radius")
            value: Math.round(SettingsData.glassCornerRadius ?? 0)
            minimum: 0
            maximum: 32
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("glassCornerRadius", value)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["thickness", "bezel", "depth"]
            settingKey: "glassThickness"
            text: I18n.tr("Thickness")
            value: Math.round(SettingsData.glassThickness ?? 120)
            minimum: 0
            maximum: 200
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("glassThickness", value)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["bezel", "edge", "width"]
            settingKey: "glassBezel"
            text: I18n.tr("Bezel")
            value: Math.round(SettingsData.glassBezel ?? 45)
            minimum: 0
            maximum: 100
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("glassBezel", value)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["ior", "index", "refraction"]
            settingKey: "glassIOR"
            text: I18n.tr("IOR")
            value: Math.round((SettingsData.glassIOR ?? 2.8) * 100)
            minimum: 100
            maximum: 400
            step: 5
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassIOR", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["scale", "ratio", "lens"]
            settingKey: "glassScaleRatio"
            text: I18n.tr("Scale ratio")
            value: Math.round((SettingsData.glassScaleRatio ?? 1.0) * 100)
            minimum: 0
            maximum: 200
            step: 5
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassScaleRatio", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["refraction", "glass", "distortion"]
            settingKey: "glassRefraction"
            text: I18n.tr("Refraction")
            value: Math.round((SettingsData.glassRefraction ?? 0.45) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassRefraction", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["blur", "radius", "softness"]
            settingKey: "glassBlurRadius"
            text: I18n.tr("Blur radius")
            value: Math.round(SettingsData.glassBlurRadius ?? 1.5)
            minimum: 0
            maximum: 64
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("glassBlurRadius", value)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["specular", "highlight", "shine"]
            settingKey: "glassSpecular"
            text: I18n.tr("Specular")
            value: Math.round((SettingsData.glassSpecular ?? 0.4) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassSpecular", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["specular", "saturation", "highlight"]
            settingKey: "glassSpecularSaturation"
            text: I18n.tr("Specular saturation")
            value: Math.round((SettingsData.glassSpecularSaturation ?? 1.15) * 100)
            minimum: 100
            maximum: 800
            step: 5
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassSpecularSaturation", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["dispersion", "chromatic", "rainbow"]
            settingKey: "glassDispersion"
            text: I18n.tr("Dispersion")
            value: Math.round((SettingsData.glassDispersion ?? 0.015) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassDispersion", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["shadow", "inner", "depth"]
            settingKey: "glassInnerShadow"
            text: I18n.tr("Inner shadow")
            value: Math.round((SettingsData.glassInnerShadow ?? 0.12) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassInnerShadow", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["shadow", "inner", "blur"]
            settingKey: "glassInnerShadowBlur"
            text: I18n.tr("Inner shadow blur")
            value: Math.round(SettingsData.glassInnerShadowBlur ?? 20)
            minimum: 0
            maximum: 64
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("glassInnerShadowBlur", value)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["shadow", "inner", "spread"]
            settingKey: "glassInnerShadowSpread"
            text: I18n.tr("Inner shadow spread")
            value: Math.round(SettingsData.glassInnerShadowSpread ?? -5)
            minimum: -32
            maximum: 32
            unit: "px"
            onSliderValueChanged: value => SettingsData.set("glassInnerShadowSpread", value)
        }

        SettingsRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["shadow", "inner", "color"]
            settingKey: "glassInnerShadowColor"
            title: I18n.tr("Inner shadow color")
            body: Rectangle {
                width: parent.width
                height: Theme.listItemHeight
                radius: Theme.cornerRadiusM
                opacity: enabled ? 1 : SettingsMetrics.disabledOpacity
                color: enabled && glassInnerShadowColorHover.containsMouse ? SettingsMetrics.controlColor : "transparent"

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingS
                    anchors.rightMargin: Theme.spacingS
                    spacing: Theme.spacingM

                    DColorSwatch {
                        width: Theme.iconSize
                        height: Theme.iconSize
                        anchors.verticalCenter: parent.verticalCenter
                        swatchColor: SettingsData.glassInnerShadowColor ?? "#ffffff"
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: SettingsData.glassInnerShadowColor ?? "#ffffff"
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                    }
                }

                MouseArea {
                    id: glassInnerShadowColorHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                    function openPicker() {
                        PopoutService.colorPickerModal.selectedColor =
                            SettingsData.glassInnerShadowColor ?? "#ffffff";
                        PopoutService.colorPickerModal.pickerTitle = I18n.tr("Inner shadow color");
                        PopoutService.colorPickerModal.onColorSelectedCallback =
                            function (selectedColor) {
                                function hex(channel) {
                                    return Math.round(channel * 255)
                                        .toString(16).padStart(2, "0");
                                }
                                SettingsData.set("glassInnerShadowColor", "#" + hex(selectedColor.r)
                                    + hex(selectedColor.g) + hex(selectedColor.b));
                            };
                        PopoutService.colorPickerModal.show();
                    }

                    onClicked: openPicker()
                }
            }
        }

        SettingsRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["tint", "color", "glass"]
            settingKey: "glassTint"
            title: I18n.tr("Tint color")
            body: Rectangle {
                width: parent.width
                height: Theme.listItemHeight
                radius: Theme.cornerRadiusM
                opacity: enabled ? 1 : SettingsMetrics.disabledOpacity
                color: enabled && glassTintHover.containsMouse ? SettingsMetrics.controlColor : "transparent"

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingS
                    anchors.rightMargin: Theme.spacingS
                    spacing: Theme.spacingM

                    DColorSwatch {
                        width: Theme.iconSize
                        height: Theme.iconSize
                        anchors.verticalCenter: parent.verticalCenter
                        swatchColor: SettingsData.glassTint ?? "#ffffff"
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: SettingsData.glassTint ?? "#ffffff"
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                    }
                }

                MouseArea {
                    id: glassTintHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                    function openPicker() {
                        PopoutService.colorPickerModal.selectedColor =
                            SettingsData.glassTint ?? "#ffffff";
                        PopoutService.colorPickerModal.pickerTitle = I18n.tr("Tint color");
                        PopoutService.colorPickerModal.onColorSelectedCallback =
                            function (selectedColor) {
                                function hex(channel) {
                                    return Math.round(channel * 255)
                                        .toString(16).padStart(2, "0");
                                }
                                SettingsData.set("glassTint", "#" + hex(selectedColor.r)
                                    + hex(selectedColor.g) + hex(selectedColor.b));
                            };
                        PopoutService.colorPickerModal.show();
                    }

                    onClicked: openPicker()
                }
            }
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["tint", "opacity", "glass"]
            settingKey: "glassTintStrength"
            text: I18n.tr("Tint opacity")
            value: Math.round((SettingsData.glassTintStrength ?? 0.0) * 100)
            minimum: 0
            maximum: 100
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassTintStrength", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["noise", "grain", "texture"]
            settingKey: "glassNoise"
            text: I18n.tr("Noise")
            value: Math.round((SettingsData.glassNoise ?? 0) * 1000)
            minimum: 0
            maximum: 100
            decimals: 3
            onSliderValueChanged: value => SettingsData.set("glassNoise", value / 1000)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["saturation", "color", "vibrance"]
            settingKey: "glassSaturation"
            text: I18n.tr("Saturation")
            value: Math.round((SettingsData.glassSaturation ?? 1.05) * 100)
            minimum: 50
            maximum: 200
            decimals: 2
            onSliderValueChanged: value => SettingsData.set("glassSaturation", value / 100)
        }

        SettingsSliderRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["passes", "quality", "blur"]
            settingKey: "glassPasses"
            text: I18n.tr("Passes")
            value: Math.round(SettingsData.glassPasses ?? 1)
            minimum: 1
            maximum: 4
            onSliderValueChanged: value => SettingsData.set("glassPasses", value)
        }

        SettingsToggleRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["specular", "rim", "shadow", "highlight"]
            settingKey: "glassEdgeHighlights"
            text: I18n.tr("Edge highlights")
            description: I18n.tr("Specular rim and inner shadow.")
            checked: SettingsData.glassEdgeHighlights ?? true
            onToggled: checked => SettingsData.set("glassEdgeHighlights", checked)
        }

        SettingsToggleRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["ssd", "titlebar", "blur", "decoration"]
            settingKey: "glassSsdBlurEnabled"
            text: I18n.tr("SSD titlebar blur")
            description: I18n.tr("Blur behind server-side window titlebars (Telegram, Qt, XWayland).")
            checked: SettingsData.glassSsdBlurEnabled ?? true
            onToggled: checked => SettingsData.set("glassSsdBlurEnabled", checked)
        }

        SettingsToggleRow {
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false)
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "gtk3", "gtk4", "nautilus", "blur"]
            settingKey: "glassGtkBlurEnabled"
            text: I18n.tr("GTK app blur")
            description: I18n.tr("Enable glass blur and translucency for GTK3/GTK4 applications.")
            checked: SettingsData.glassGtkBlurEnabled ?? true
            onToggled: checked => SettingsData.set("glassGtkBlurEnabled", checked)
        }

        SettingsButtonGroupRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "blur", "mode", "chrome", "sidebar", "headerbar", "full"]
            settingKey: "glassGtkBlurMode"
            text: I18n.tr("GTK blur area")
            description: I18n.tr("Choose which regions of GTK windows receive glass blur.")
            model: [I18n.tr("Chrome"), I18n.tr("Sidebar"), I18n.tr("Headerbar"), I18n.tr("Full")]
            values: ["chrome", "sidebar", "headerbar", "full"]
            value: SettingsData.glassGtkBlurMode ?? "chrome"
            fallbackValue: "chrome"
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassGtkBlurEnabled ?? true)
            onValueSelected: value => SettingsData.set("glassGtkBlurMode", value)
        }

        SettingsSliderRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "window", "opacity", "transparency"]
            settingKey: "glassGtkWindowOpacity"
            text: I18n.tr("GTK window opacity")
            value: Math.round((SettingsData.glassGtkWindowOpacity ?? 0.78) * 100)
            minimum: 5
            maximum: 100
            unit: "%"
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassGtkBlurEnabled ?? true)
            onSliderValueChanged: value => SettingsData.set("glassGtkWindowOpacity", value / 100)
        }

        SettingsSliderRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "headerbar", "opacity", "transparency"]
            settingKey: "glassGtkHeaderOpacity"
            text: I18n.tr("GTK headerbar opacity")
            value: Math.round((SettingsData.glassGtkHeaderOpacity ?? 0.80) * 100)
            minimum: 5
            maximum: 100
            unit: "%"
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassGtkBlurEnabled ?? true)
            onSliderValueChanged: value => SettingsData.set("glassGtkHeaderOpacity", value / 100)
        }

        SettingsSliderRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "sidebar", "opacity", "transparency"]
            settingKey: "glassGtkSidebarOpacity"
            text: I18n.tr("GTK sidebar opacity")
            value: Math.round((SettingsData.glassGtkSidebarOpacity ?? 0.80) * 100)
            minimum: 5
            maximum: 100
            unit: "%"
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassGtkBlurEnabled ?? true)
            onSliderValueChanged: value => SettingsData.set("glassGtkSidebarOpacity", value / 100)
        }

        SettingsSliderRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "secondary", "sidebar", "opacity"]
            settingKey: "glassGtkSecondaryOpacity"
            text: I18n.tr("GTK secondary sidebar opacity")
            value: Math.round((SettingsData.glassGtkSecondaryOpacity ?? 0.83) * 100)
            minimum: 5
            maximum: 100
            unit: "%"
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassGtkBlurEnabled ?? true)
            onSliderValueChanged: value => SettingsData.set("glassGtkSecondaryOpacity", value / 100)
        }

        SettingsToggleRow {
            visible: WindowEffectsService.blurAvailable && BlurService.available
            tab: "theme"
            tags: ["gtk", "maximized", "fullscreen", "opaque", "solid"]
            settingKey: "glassGtkOpaqueWhenMaximized"
            text: I18n.tr("Opaque when maximized")
            description: I18n.tr("Disable GTK glass translucency when a window is maximized or fullscreen.")
            checked: SettingsData.glassGtkOpaqueWhenMaximized ?? false
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.blurEnabled ?? false) && (SettingsData.glassGtkBlurEnabled ?? true)
            onToggled: checked => SettingsData.set("glassGtkOpaqueWhenMaximized", checked)
        }


        SettingsToggleRow {
            enabled: !(SettingsData.paperModeEnabled ?? false)
            visible: WindowEffectsService.blurAvailable
            tab: "theme"
            tags: ["force", "transparency", "opacity", "compositor", "window", "app"]
            settingKey: "compositorForceTransparency"
            text: I18n.tr("Force window transparency (compositor)")
            description: I18n.tr("Force compositor-level transparency on all app windows (independent of ext-background-effect and GTK opacity) so Blur or Rain Glass shows through opaque apps.")
            checked: SettingsData.compositorForceTransparency ?? false
            onToggled: checked => SettingsData.set("compositorForceTransparency", checked)
        }

        SettingsSliderRow {
            visible: WindowEffectsService.blurAvailable
            tab: "theme"
            tags: ["force", "opacity", "transparency", "window", "compositor"]
            settingKey: "compositorForceOpacity"
            text: I18n.tr("Forced window opacity")
            value: Math.round((SettingsData.compositorForceOpacity ?? 0.88) * 100)
            minimum: 40
            maximum: 100
            unit: "%"
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.compositorForceTransparency ?? false)
            onSliderValueChanged: value => SettingsData.set("compositorForceOpacity", value / 100)
        }

        SettingsToggleRow {
            visible: WindowEffectsService.blurAvailable
            tab: "theme"
            tags: ["force", "maximized", "opaque", "window", "compositor"]
            settingKey: "compositorForceSkipMaximized"
            text: I18n.tr("Opaque when maximized")
            description: I18n.tr("Keep maximized windows fully opaque while forced transparency is active (fullscreen windows are always opaque).")
            checked: SettingsData.compositorForceSkipMaximized ?? false
            enabled: !(SettingsData.paperModeEnabled ?? false) && (SettingsData.compositorForceTransparency ?? false)
            onToggled: checked => SettingsData.set("compositorForceSkipMaximized", checked)
        }
    }

    SettingsCard {
        tab: "theme"
        tags: ["corner", "radius", "rounded", "square", "fixed", "material", "shape", "window"]
        title: I18n.tr("Corners")
        settingKey: "surfaceCorners"

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["corner", "radius", "rounded", "square", "fixed", "material", "shape"]
            settingKey: "radiusMode"
            text: I18n.tr("Corner style")
            model: [I18n.tr("Material", "corner style: Material shape scale with a strength slider"), I18n.tr("Fixed", "corner style: one radius for every corner")]
            currentIndex: SettingsData.radiusMode === "fixed" ? 1 : 0
            onSelectionChanged: (index, selected) => {
                if (selected)
                    SettingsData.set("radiusMode", index === 1 ? "fixed" : "scale");
            }
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["corner", "radius", "rounded", "square", "strength"]
            settingKey: "radiusStrength"
            visible: SettingsData.radiusMode !== "fixed"
            text: I18n.tr("Radius strength", "global component corner rounding")
            description: I18n.tr("50 uses Material shapes. Lower values reduce rounding; higher values increase it.", "radius strength slider description")
            minimumLabel: I18n.tr("Square")
            value: SettingsData.radiusStrength
            minimum: 0
            maximum: 100
            unit: ""
            onSliderValueChanged: newValue => SettingsData.set("radiusStrength", newValue)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["corner", "radius", "rounded", "square", "fixed"]
            settingKey: "fixedRadius"
            visible: SettingsData.radiusMode === "fixed"
            text: I18n.tr("Corner radius")
            minimumLabel: I18n.tr("Square")
            value: SettingsData.fixedRadius
            minimum: 0
            maximum: 32
            unit: "px"
            onSliderValueChanged: newValue => SettingsData.set("fixedRadius", newValue)
        }

        SettingsToggleSliderRow {
            tab: "theme"
            tags: ["window", "corner", "radius", "match", "follow", "link", "strength", "rounded", "popout", "menu", "modal", "compositor", "niri", "hyprland", "mango"]
            settingKey: "windowRadius"
            text: I18n.tr("Override window radius", "toggle: stop the window radius following the corner style setting")
            visible: root.windowRadiusKey !== ""
            checked: Theme.compositorRadiusOverride >= 0
            value: Theme.windowRadius
            minimum: 0
            maximum: 64
            unit: "px"
            onToggled: checked => SettingsData.set(root.windowRadiusKey, checked ? Math.round(Theme.windowRadius) : -1)
            onSliderDragFinished: finalValue => SettingsData.set(root.windowRadiusKey, finalValue)
        }
    }

    SettingsCard {
        tab: "theme"
        tags: ["focus", "ring", "keyboard", "scrollbar", "scrollbars"]
        title: I18n.tr("Controls")
        settingKey: "surfaceControls"

        SettingsToggleCard {
            tab: "theme"
            tags: ["focus", "ring", "keyboard", "outline", "highlight"]
            settingKey: "focusRingEnabled"
            iconName: "center_focus_strong"
            title: I18n.tr("Focus ring")
            checked: SettingsData.focusRingEnabled
            onToggled: checked => SettingsData.set("focusRingEnabled", checked)

            SettingsSliderRow {
                tab: "theme"
                tags: ["focus", "ring", "thickness", "width"]
                settingKey: "focusRingWidth"
                text: I18n.tr("Thickness")
                value: Math.round(SettingsData.focusRingWidth * 10)
                minimum: 10
                maximum: 40
                step: 5
                decimals: 1
                unit: "px"
                onSliderValueChanged: newValue => SettingsData.set("focusRingWidth", newValue / 10)
            }

            SettingsDropdownRow {
                tab: "theme"
                tags: ["focus", "ring", "color"]
                settingKey: "focusRingColor"
                text: I18n.tr("Color")
                options: [I18n.tr("Primary", "surface border color"), I18n.tr("Secondary", "surface border color"), I18n.tr("Outline", "surface border color"), I18n.tr("Text Color", "surface border color")]
                optionColorMap: ({
                        [I18n.tr("Primary", "surface border color")]: Theme.primary,
                        [I18n.tr("Secondary", "surface border color")]: Theme.secondary,
                        [I18n.tr("Outline", "surface border color")]: Theme.outline,
                        [I18n.tr("Text Color", "surface border color")]: Theme.surfaceText
                    })
                currentValue: {
                    switch (SettingsData.focusRingColor) {
                    case "secondary":
                        return I18n.tr("Secondary", "surface border color");
                    case "outline":
                        return I18n.tr("Outline", "surface border color");
                    case "surfaceText":
                        return I18n.tr("Text Color", "surface border color");
                    default:
                        return I18n.tr("Primary", "surface border color");
                    }
                }
                onValueChanged: value => {
                    switch (value) {
                    case I18n.tr("Secondary", "surface border color"):
                        SettingsData.set("focusRingColor", "secondary");
                        return;
                    case I18n.tr("Outline", "surface border color"):
                        SettingsData.set("focusRingColor", "outline");
                        return;
                    case I18n.tr("Text Color", "surface border color"):
                        SettingsData.set("focusRingColor", "surfaceText");
                        return;
                    }
                    SettingsData.set("focusRingColor", "primary");
                }
            }
        }

        SettingsToggleCard {
            tab: "theme"
            tags: ["scroll", "scrollbar", "scrollbars", "list", "page"]
            settingKey: "scrollbarsEnabled"
            iconName: "unfold_more"
            title: I18n.tr("Scrollbars", "theme settings toggle, show scrollbars on lists and pages")
            checked: SettingsData.scrollbarsEnabled
            onToggled: checked => SettingsData.set("scrollbarsEnabled", checked)
        }
    }

    Repeater {
        model: [
            {
                kind: "bar",
                title: I18n.tr("Bars"),
                settingKey: "barOpacityOverrides"
            },
            {
                kind: "dock",
                title: I18n.tr("Docks"),
                settingKey: "dockOpacityOverrides"
            }
        ]

        SettingsCard {
            id: targetCard

            required property var modelData
            readonly property var targets: root.opacityTargets.filter(target => target.kind === modelData.kind)
            readonly property var activeTargets: targets.filter(target => target.enabled)
            readonly property var hiddenTargets: targets.filter(target => !target.enabled)
            // String keys: a config edit must not rebuild the row holding the focused control
            readonly property string activeKeys: activeTargets.map(target => target.key).join("\n")
            readonly property string hiddenKeys: hiddenTargets.map(target => target.key).join("\n")
            property bool showHidden: false

            tab: "theme"
            tags: ["surface", "opacity", "transparency", modelData.kind, "override"]
            title: modelData.title
            settingKey: modelData.settingKey
            visible: targets.length > 0

            SettingsControlledBy {
                visible: targetCard.modelData.kind === "dock" && SettingsData.connectedFrameModeActive && targetCard.activeTargets.some(target => !target.overlay)
                parentModal: root.parentModal
                section: "frameSurfaceOpacity"
                settingLabel: I18n.tr("Opacity")
                reason: I18n.tr("Managed by Frame in Connected Mode")
            }

            Repeater {
                model: targetCard.activeKeys ? targetCard.activeKeys.split("\n") : []
                delegate: opacityTargetRow
            }

            // [patch lokal] bar widget style shortcut
            SettingsRow {
                tab: "theme"
                tags: ["bar", "widget", "pill", "island", "style", "opacity", "transparency", "outline"]
                settingKey: "barWidgetStyleShortcut"
                visible: targetCard.modelData.kind === "bar"
                title: I18n.tr("Widget pills & islands")
                subtitle: I18n.tr("Adjust pill style, opacity, padding, and outline in Bars → Appearance → Widgets")
                iconName: "widgets"
                clickable: true
                onClicked: {
                    if (!root.parentModal)
                        return;
                    SettingsSearchService.navigateToSection("barWidgets");
                    root.parentModal.navigateTo("dankbar_appearance");
                }

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: I18n.isRtl ? "chevron_left" : "chevron_right"
                    size: Theme.iconSize
                    color: Theme.onSurfaceVariant
                }
            }

            SettingsRow {
                tab: "theme"
                tags: ["surface", "opacity", "transparency", targetCard.modelData.kind, "hidden", "disabled"]
                title: I18n.tr("Hidden (%1)", "island settings: hidden groups divider, %1 is count").arg(targetCard.hiddenTargets.length)
                iconName: "visibility_off"
                visible: targetCard.hiddenTargets.length > 0
                clickable: true
                onClicked: targetCard.showHidden = !targetCard.showHidden

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: targetCard.showHidden ? "expand_less" : "expand_more"
                    size: Theme.iconSize
                    color: Theme.onSurfaceVariant
                }
            }

            Repeater {
                model: targetCard.showHidden && targetCard.hiddenKeys ? targetCard.hiddenKeys.split("\n") : []
                delegate: opacityTargetRow
            }
        }
    }

    // [patch lokal] popup opacity mode
    SettingsCard {
        tab: "theme"
        tags: ["popup", "popout", "dashboard", "control center", "launcher", "menu", "notifications", "opacity", "transparency", "blur", "override"]
        title: I18n.tr("Popups")
        settingKey: "popupOpacitySection"

        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["popup", "popout", "dashboard", "control center", "launcher", "menu", "notifications", "opacity", "transparency", "blur", "follow", "default", "override"]
            settingKey: "popupOpacityMode"
            text: I18n.tr("Opacity mode")
            description: I18n.tr("Applies to Dashboard, Control Center, Launcher, menus, and notifications.")
            model: [I18n.tr("Default"), I18n.tr("Follow blur"), I18n.tr("Override")]
            values: ["default", "follow_blur", "override"]
            value: SettingsData.popupOpacityMode ?? "default"
            fallbackValue: "default"
            onValueSelected: value => SettingsData.set("popupOpacityMode", value)
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["popup", "popout", "dashboard", "control center", "launcher", "menu", "notifications", "opacity", "transparency"]
            settingKey: "popupTransparencyOverride"
            visible: (SettingsData.popupOpacityMode ?? "default") === "override"
            text: I18n.tr("Opacity")
            value: Math.round((SettingsData.popupTransparency ?? 1.0) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            onSliderValueChanged: newValue => SettingsData.set("popupTransparency", newValue / 100)
        }
    }

    SettingsCard {
        tab: "theme"
        tags: ["floating", "window", "settings", "notepad", "authentication", "polkit", "opacity", "transparency", "foreground", "tile", "tiling", "override"]
        title: I18n.tr("Floating windows")
        settingKey: "floatingWindows"

        // [patch lokal] floating window opacity mode
        SettingsButtonGroupRow {
            tab: "theme"
            tags: ["floating", "window", "sync", "global", "surface", "opacity", "override", "blur", "follow", "default"]
            settingKey: "floatingWindowOpacityMode"
            text: I18n.tr("Opacity mode")
            description: I18n.tr("Default follows shell surfaces, Follow blur uses Background Effect opacity, Override sets a custom opacity.")
            model: [I18n.tr("Default"), I18n.tr("Follow blur"), I18n.tr("Override")]
            values: ["default", "follow_blur", "override"]
            value: SettingsData.floatingWindowOpacityMode ?? (root.followsSurfaces ? "default" : "override")
            fallbackValue: "default"
            onValueSelected: value => {
                SettingsData.set("floatingWindowOpacityMode", value);
                SettingsData.set("floatingWindowSyncGlobal", value !== "override");
            }
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["floating", "window", "opacity", "transparency", "settings", "notepad", "authentication", "polkit"]
            settingKey: "floatingWindowTransparency"
            visible: (SettingsData.floatingWindowOpacityMode ?? (root.followsSurfaces ? "default" : "override")) === "override"
            text: I18n.tr("Opacity")
            value: Math.round((SettingsData.floatingWindowTransparency ?? 1.0) * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            onSliderValueChanged: newValue => SettingsData.set("floatingWindowTransparency", newValue / 100)
        }

        SettingsToggleSliderRow {
            tab: "theme"
            tags: ["floating", "window", "foreground", "layers", "opacity", "transparency", "contrast", "cards", "blur", "glass"]
            settingKey: "floatingWindowForegroundLayers"
            visible: ((SettingsData.floatingWindowOpacityMode ?? (root.followsSurfaces ? "default" : "override")) === "override") && !((SettingsData.macTahoeUiEnabled ?? false) && !(SettingsData.paperModeEnabled ?? false))
            valueKeys: ["floatingWindowForegroundTransparency"]
            text: I18n.tr("Foreground layers")
            checked: Theme.floatingWindowForegroundLayers
            value: Math.round(Theme.floatingWindowForegroundTransparency * 100)
            minimum: 0
            maximum: 100
            unit: "%"
            onToggled: checked => SettingsData.set("floatingWindowForegroundLayers", checked)
            onSliderValueChanged: newValue => SettingsData.set("floatingWindowForegroundTransparency", newValue / 100)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["floating", "window", "title", "bar", "header", "csd", "decoration", "compositor", "kwin", "controls"]
            settingKey: "floatingWindowTitleBars"
            text: I18n.tr("Title bars")
            description: I18n.tr("Off lets the compositor decorate DMS windows. Open windows update when reopened.", "theme floating windows section, title bars toggle description")
            checked: SettingsData.floatingWindowTitleBars
            onToggled: checked => SettingsData.set("floatingWindowTitleBars", checked)
        }

        SettingsToggleRow {
            tab: "theme"
            tags: ["floating", "window", "tile", "tiling", "compositor", "rule", "niri", "hyprland", "mango"]
            settingKey: "dmsWindowsFloating"
            text: I18n.tr("Open floating")
            description: I18n.tr("Adds a compositor window rule so DMS windows such as Settings open floating", "theme floating windows section, open floating toggle description")
            visible: windowRulesInclude.compositorSupported
            checked: CompositorService.dmsWindowFloatingActive
            modified: !checked
            onToggled: checked => {
                CompositorService.setDmsWindowFloatingRule(checked);
                if (checked)
                    windowRulesInclude.check();
            }
        }

        IncludeSetupBanner {
            include: windowRulesInclude
            visibleCondition: windowRulesInclude.compositorSupported && CompositorService.dmsWindowFloatingActive
        }
    }

    Component {
        id: opacityTargetRow

        Column {
            id: overrideRow

            required property string modelData
            readonly property var target: root.opacityTargets.find(entry => entry.key === modelData) ?? null
            readonly property string mode: target?.opacityMode ?? "default"

            width: parent?.width ?? 0
            spacing: 0

            SettingsButtonGroupRow {
                tab: "theme"
                tags: ["surface", "opacity", "transparency", "bar", "dock", "override", "blur", "follow", "default"]
                settingKey: "surfaceOpacity_" + overrideRow.modelData.replace(":", "_")
                text: overrideRow.target?.name ?? ""
                description: overrideRow.target?.frame ? I18n.tr("Frame") : ""
                model: [I18n.tr("Default"), I18n.tr("Follow blur"), I18n.tr("Override")]
                values: ["default", "follow_blur", "override"]
                value: overrideRow.mode
                fallbackValue: "default"
                onValueSelected: value => root.setOpacityOverride(overrideRow.target, {
                        opacityMode: value,
                        followInterfaceStyle: value !== "override"
                    })
            }

            SettingsSliderRow {
                tab: "theme"
                tags: ["surface", "opacity", "transparency", "bar", "dock", "override"]
                settingKey: "surfaceOpacityValue_" + overrideRow.modelData.replace(":", "_")
                visible: overrideRow.mode === "override"
                text: I18n.tr("Opacity")
                value: Math.round((overrideRow.target?.transparency ?? 1) * 100)
                minimum: 0
                maximum: 100
                unit: "%"
                onSliderDragFinished: finalValue => root.setOpacityOverride(overrideRow.target, {
                        transparency: finalValue / 100
                    })
            }
        }
    }

    SettingsCard {
        tab: "theme"
        tags: ["button", "color", "accent"]
        title: I18n.tr("Colors")
        settingKey: "surfaceColors"

        SettingsDropdownRow {
            tab: "theme"
            tags: ["button", "color", "primary", "accent", "action"]
            settingKey: "buttonColorMode"
            text: I18n.tr("Button color")
            options: [I18n.tr("Primary", "button color option"), I18n.tr("Primary Container", "button color option"), I18n.tr("Secondary", "button color option"), I18n.tr("Surface Variant", "button color option")]
            optionColorMap: ({
                    [I18n.tr("Primary", "button color option")]: Theme.roleColor("primary"),
                    [I18n.tr("Primary Container", "button color option")]: Theme.roleColor("primaryContainer"),
                    [I18n.tr("Secondary", "button color option")]: Theme.roleColor("secondary"),
                    [I18n.tr("Surface Variant", "button color option")]: Theme.roleColor("surfaceVariant")
                })
            currentValue: {
                switch (SettingsData.buttonColorMode) {
                case "primaryContainer":
                    return I18n.tr("Primary Container", "button color option");
                case "secondary":
                    return I18n.tr("Secondary", "button color option");
                case "surfaceVariant":
                    return I18n.tr("Surface Variant", "button color option");
                default:
                    return I18n.tr("Primary", "button color option");
                }
            }
            onValueChanged: value => {
                switch (value) {
                case I18n.tr("Primary Container", "button color option"):
                    SettingsData.set("buttonColorMode", "primaryContainer");
                    return;
                case I18n.tr("Secondary", "button color option"):
                    SettingsData.set("buttonColorMode", "secondary");
                    return;
                case I18n.tr("Surface Variant", "button color option"):
                    SettingsData.set("buttonColorMode", "surfaceVariant");
                    return;
                }
                SettingsData.set("buttonColorMode", "primary");
            }
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["container", "accent", "color", "saturation", "tint", "pastel", "primary", "card"]
            settingKey: "containerSaturation"
            text: I18n.tr("Container saturation", "theme setting, saturation of tinted accent containers")
            description: I18n.tr("Tinted cards and badges across the shell", "container saturation setting description")
            value: SettingsData.containerSaturation
            minimum: 0
            maximum: 200
            unit: "%"
            step: 5
            onSliderValueChanged: newValue => SettingsData.set("containerSaturation", newValue)
        }
    }

    SettingsCard {
        tab: "theme"
        tags: ["control center", "icon", "scale", "size", "tile"]
        title: I18n.tr("Control Center", "Control Center")
        settingKey: "controlCenterIcons"

        SettingsDropdownRow {
            tab: "theme"
            tags: ["control", "center", "tile", "button", "color", "active"]
            settingKey: "controlCenterTileColorMode"
            text: I18n.tr("Tile color", "control center tile color dropdown label")
            options: [I18n.tr("Primary", "tile color option"), I18n.tr("Primary Container", "tile color option"), I18n.tr("Secondary", "tile color option"), I18n.tr("Surface Variant", "tile color option")]
            optionColorMap: ({
                    [I18n.tr("Primary", "tile color option")]: Theme.roleColor("primary"),
                    [I18n.tr("Primary Container", "tile color option")]: Theme.roleColor("primaryContainer"),
                    [I18n.tr("Secondary", "tile color option")]: Theme.roleColor("secondary"),
                    [I18n.tr("Surface Variant", "tile color option")]: Theme.roleColor("surfaceVariant")
                })
            currentValue: {
                switch (SettingsData.controlCenterTileColorMode) {
                case "primaryContainer":
                    return I18n.tr("Primary Container", "tile color option");
                case "secondary":
                    return I18n.tr("Secondary", "tile color option");
                case "surfaceVariant":
                    return I18n.tr("Surface Variant", "tile color option");
                default:
                    return I18n.tr("Primary", "tile color option");
                }
            }
            onValueChanged: value => {
                switch (value) {
                case I18n.tr("Primary Container", "tile color option"):
                    SettingsData.set("controlCenterTileColorMode", "primaryContainer");
                    return;
                case I18n.tr("Secondary", "tile color option"):
                    SettingsData.set("controlCenterTileColorMode", "secondary");
                    return;
                case I18n.tr("Surface Variant", "tile color option"):
                    SettingsData.set("controlCenterTileColorMode", "surfaceVariant");
                    return;
                }
                SettingsData.set("controlCenterTileColorMode", "primary");
            }
        }

        SettingsSliderRow {
            tab: "theme"
            tags: ["control", "center", "icon", "scale", "size", "tile", "header"]
            settingKey: "controlCenterIconScale"
            text: I18n.tr("Icon scale")
            minimum: 50
            maximum: 150
            step: 5
            unit: ""
            decimals: 2
            value: Math.round(SettingsData.controlCenterIconScale * 100)
            onSliderValueChanged: value => SettingsData.set("controlCenterIconScale", value / 100)
        }
    }
}

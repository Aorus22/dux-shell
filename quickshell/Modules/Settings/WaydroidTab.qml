pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

Item {
    id: root

    property var parentModal: null

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    readonly property string helper: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-labwc-waydroid-set"

    property bool loading: true
    property bool busy: false
    property bool installed: true
    property bool sessionRunning: false
    property bool containerRunning: false
    property string ipAddress: ""
    property bool serverDecoration: false
    property bool letterbox: false
    property string widthValue: ""
    property string heightValue: ""
    property string statusError: ""

    readonly property var presets: [
        { key: "351x780", label: I18n.tr("Compact"), w: "351", h: "780" },
        { key: "450x1000", label: I18n.tr("HD+"), w: "450", h: "1000" },
        { key: "540x1200", label: I18n.tr("FHD+"), w: "540", h: "1200" },
        { key: "auto", label: I18n.tr("Auto"), w: "", h: "" },
        { key: "custom", label: I18n.tr("Custom"), w: "", h: "" }
    ]

    readonly property string activePresetKey: {
        if (widthValue === "" && heightValue === "")
            return "auto";
        const combo = widthValue + "x" + heightValue;
        for (const item of presets) {
            if (item.key === combo)
                return item.key;
        }
        return "custom";
    }

    function refreshStatus() {
        Proc.runCommand("waydroid-settings-status", [helper, "status"], (out, exitCode) => {
            loading = false;
            if (exitCode !== 0 || !out) {
                statusError = out ? String(out).trim() : I18n.tr("Failed to query Waydroid status");
                return;
            }
            try {
                const data = JSON.parse(String(out).trim());
                installed = data.installed !== false;
                sessionRunning = !!data.sessionRunning;
                containerRunning = !!data.containerRunning;
                ipAddress = String(data.ip || "");
                serverDecoration = !!data.serverDecoration;
                letterbox = !!data.letterbox;
                widthValue = String(data.width || "");
                heightValue = String(data.height || "");
                statusError = "";
            } catch (e) {
                statusError = I18n.tr("Invalid status response");
            }
        }, 0, 5000, root);
    }

    function updateWindowRule(deco, lb) {
        serverDecoration = deco;
        letterbox = lb;
        Proc.runCommand("waydroid-window-rule", [
            helper, "window-rule",
            "--decoration", deco ? "yes" : "no",
            "--letterbox", lb ? "yes" : "no"
        ], (out, exitCode) => {
            if (exitCode !== 0) {
                ToastService.showError(out ? String(out).trim() : I18n.tr("Failed to update labwc rule"));
                refreshStatus();
                return;
            }
            ToastService.showInfo(I18n.tr("Waydroid window rule applied"));
        }, 0, 4000, root);
    }

    function applyResolution(restartAfter) {
        const w = widthValue.trim();
        const h = heightValue.trim();
        let args;
        if (w === "" && h === "") {
            args = [helper, "resolution", "reset"];
        } else {
            const wi = Number(w);
            const hi = Number(h);
            if (!Number.isInteger(wi) || !Number.isInteger(hi) || wi < 200 || wi > 4096 || hi < 200 || hi > 4096) {
                ToastService.showError(I18n.tr("Width and height must be integers between 200 and 4096"));
                return;
            }
            args = [helper, "resolution", String(wi), String(hi)];
        }
        busy = true;
        Proc.runCommand("waydroid-set-res", args, (out, exitCode) => {
            if (exitCode !== 0) {
                busy = false;
                ToastService.showError(out ? String(out).trim() : I18n.tr("Failed to update Waydroid resolution"));
                return;
            }
            if (restartAfter) {
                runSessionAction("restart", I18n.tr("Resolution saved and Waydroid restarted"));
            } else {
                busy = false;
                ToastService.showInfo(I18n.tr("Waydroid resolution saved (restart session to apply)"));
                refreshStatus();
            }
        }, 0, 6000, root);
    }

    function runSessionAction(action, successToast) {
        busy = true;
        Proc.runCommand("waydroid-session-" + action, [helper, action], (out, exitCode) => {
            busy = false;
            if (exitCode !== 0) {
                ToastService.showError(out ? String(out).trim() : I18n.tr("Waydroid action failed"));
            } else if (successToast) {
                ToastService.showInfo(successToast);
            }
            refreshTimer.restart();
        }, 0, 12000, root);
    }

    Timer {
        id: refreshTimer
        interval: 800
        repeat: false
        onTriggered: root.refreshStatus()
    }

    Component.onCompleted: refreshStatus()

    SettingsPage {
        id: mainColumn

        SettingsCard {
            tab: "waydroid"
            tags: ["waydroid", "android", "session", "container", "status"]
            title: I18n.tr("Waydroid")
            settingKey: "waydroidSession"
            iconName: "smartphone"

            SettingsRow {
                tab: "waydroid"
                tags: ["waydroid", "session", "container", "status", "open", "stop", "restart"]
                title: {
                    if (!root.installed)
                        return I18n.tr("Waydroid is not installed");
                    if (root.sessionRunning)
                        return I18n.tr("Session running");
                    if (root.containerRunning)
                        return I18n.tr("Container running (session stopped)");
                    return I18n.tr("Stopped");
                }
                subtitle: {
                    if (root.statusError !== "")
                        return root.statusError;
                    if (root.ipAddress !== "")
                        return I18n.tr("ADB / Container IP: %1").arg(root.ipAddress);
                    return I18n.tr("Manage the Android container session and window appearance.");
                }
                iconName: "smartphone"

                Row {
                    spacing: Theme.spacingS

                    DButton {
                        text: I18n.tr("Open")
                        iconName: "open_in_new"
                        variant: "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        enabled: root.installed && !root.busy
                        onClicked: root.runSessionAction("open", I18n.tr("Opening Waydroid"))
                    }

                    DButton {
                        text: I18n.tr("Restart")
                        iconName: "refresh"
                        variant: "outlined"
                        buttonHeight: Theme.buttonHeightXS
                        enabled: root.installed && !root.busy && root.sessionRunning
                        onClicked: root.runSessionAction("restart", I18n.tr("Restarting Waydroid session"))
                    }

                    DButton {
                        text: I18n.tr("Stop")
                        iconName: "stop"
                        variant: "outlined"
                        danger: true
                        buttonHeight: Theme.buttonHeightXS
                        enabled: root.installed && !root.busy && root.sessionRunning
                        onClicked: root.runSessionAction("stop", I18n.tr("Waydroid session stopped"))
                    }
                }
            }
        }

        SettingsCard {
            tab: "waydroid"
            tags: ["waydroid", "labwc", "window", "titlebar", "letterbox", "resize", "scale", "decoration"]
            title: I18n.tr("Window behavior (labwc)")
            settingKey: "waydroidWindowBehavior"
            iconName: "aspect_ratio"
            visible: CompositorService.isLabwc

            SettingsToggleRow {
                tab: "waydroid"
                tags: ["waydroid", "titlebar", "decoration", "ssd", "move", "minimize", "close", "labwc"]
                settingKey: "waydroidServerDecoration"
                text: I18n.tr("Show window titlebar")
                description: I18n.tr("Force server-side titlebar and borders on Waydroid so it can be dragged, minimized, and closed.")
                checked: root.serverDecoration
                onToggled: checked => root.updateWindowRule(checked, root.letterbox)
            }

            SettingsToggleRow {
                tab: "waydroid"
                tags: ["waydroid", "letterbox", "scale", "aspect", "ratio", "resize", "maximize", "fullscreen", "black", "labwc"]
                settingKey: "waydroidLetterbox"
                text: I18n.tr("Letterbox scaling")
                description: I18n.tr("Keep Waydroid's internal resolution and aspect ratio when resizing, maximizing, or fullscreening the window.")
                checked: root.letterbox
                onToggled: checked => root.updateWindowRule(root.serverDecoration, checked)
            }
        }

        SettingsCard {
            tab: "waydroid"
            tags: ["waydroid", "resolution", "width", "height", "aspect", "ratio", "phone", "display"]
            title: I18n.tr("Display resolution")
            settingKey: "waydroidResolution"
            iconName: "display_settings"

            SettingsButtonGroupRow {
                tab: "waydroid"
                tags: ["waydroid", "preset", "resolution", "compact", "hd", "fhd", "auto"]
                settingKey: "waydroidResolutionPreset"
                text: I18n.tr("Preset")
                description: I18n.tr("Sets persist.waydroid.width and persist.waydroid.height. Auto uses full screen.")
                model: root.presets.map(p => p.label)
                values: root.presets.map(p => p.key)
                value: root.activePresetKey
                fallbackValue: "custom"
                onValueSelected: key => {
                    if (key === "custom")
                        return;
                    const found = root.presets.find(p => p.key === key);
                    if (!found)
                        return;
                    root.widthValue = found.w;
                    root.heightValue = found.h;
                }
            }

            SettingsTextFieldRow {
                tab: "waydroid"
                tags: ["waydroid", "width", "resolution"]
                leftIconName: "swap_horiz"
                text: I18n.tr("Width (px)")
                placeholderText: I18n.tr("Empty = Auto")
                value: root.widthValue
                onValueEdited: value => root.widthValue = value
            }

            SettingsTextFieldRow {
                tab: "waydroid"
                tags: ["waydroid", "height", "resolution"]
                leftIconName: "swap_vert"
                text: I18n.tr("Height (px)")
                placeholderText: I18n.tr("Empty = Auto")
                value: root.heightValue
                onValueEdited: value => root.heightValue = value
            }

            SettingsRow {
                tab: "waydroid"
                tags: ["waydroid", "apply", "restart", "resolution"]
                title: I18n.tr("Apply resolution")
                subtitle: I18n.tr("Changes to persist.waydroid.* take effect after restarting the Waydroid session.")
                iconName: "check_circle"

                Row {
                    spacing: Theme.spacingS

                    DButton {
                        text: I18n.tr("Save")
                        variant: "outlined"
                        buttonHeight: Theme.buttonHeightXS
                        enabled: root.installed && !root.busy
                        onClicked: root.applyResolution(false)
                    }

                    DButton {
                        text: I18n.tr("Save & Restart")
                        iconName: "restart_alt"
                        variant: "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        enabled: root.installed && !root.busy
                        onClicked: root.applyResolution(true)
                    }
                }
            }
        }
    }
}

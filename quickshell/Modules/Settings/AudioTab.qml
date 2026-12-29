import QtQuick
import Quickshell
import qs.Common
import qs.Modals.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

Item {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    property var outputDevices: []
    property var inputDevices: []
    property var parentModal: null
    property var editingDevice: null
    property string editingDeviceType: ""
    property bool isReloadingAudio: false
    property bool showDisabledOutputCards: false
    property var deviceSetKey: null

    readonly property var playbackStreams: AudioService.pipewireNodes.filter(node => node.audio && node.isSink && node.isStream && !AudioService.isOwnStream(node))
    // One app can open several identical streams (a Meet tab opens two), so they share a row
    readonly property var playbackGroups: {
        const seen = new Set();
        return playbackStreams.filter(node => {
            const key = streamKey(node);
            return !seen.has(key) && seen.add(key);
        });
    }

    // Flatpak provides a portal app id, regular apps only provide application.name
    function streamAppId(node) {
        const props = node?.properties ?? {};
        return props["pipewire.access.portal.app_id"] || props["application.name"] || "";
    }

    function streamKey(node) {
        return [streamAppId(node), AudioService.displayName(node), node?.properties?.["media.name"] || ""].join("\n");
    }

    function volumeOf(node) {
        return Math.round((node?.audio?.volume ?? 0) * 100);
    }

    function setVolume(nodes, percent) {
        SessionData.suppressOSDTemporarily();
        for (const node of nodes) {
            if (!node?.audio)
                continue;
            node.audio.volume = percent / 100;
            if (percent > 0 && node.audio.muted)
                node.audio.muted = false;
        }
    }

    function setMuted(nodes, muted) {
        SessionData.suppressOSDTemporarily();
        for (const node of nodes) {
            if (node?.audio)
                node.audio.muted = muted;
        }
    }

    function openRenameDialog(device, type) {
        editingDevice = device;
        editingDeviceType = type;
        renameDialog.show(AudioService.displayName(device));
    }

    function confirmDisableCard(card) {
        disableCardConfirm.showWithOptions({
            "title": I18n.tr("Disable %1?", "audio settings confirmation title, %1 is the sound card name").arg(card.description),
            "message": I18n.tr("Every output and input of this sound card turns off until you enable it again", "audio settings confirmation message before disabling a sound card"),
            "confirmText": I18n.tr("Disable", "audio settings button that turns a sound card off"),
            "danger": true,
            "onConfirm": () => AudioService.setCardProfile(card.name, "off", (ok, message) => {
                    if (!ok)
                        ToastService.showToast(message, ToastService.levelError);
                })
        });
    }

    function saveDeviceName(name) {
        if (!editingDevice)
            return;
        AudioService.setDeviceAlias(editingDevice.name, name);
        renameDialog.hide();
    }

    function updateDeviceList() {
        const devices = AudioService.allNodes.filter(node => node.audio && (SettingsData.audioShowStreamDevices || !node.isStream));
        const byName = (a, b) => AudioService.displayName(a).toLowerCase().localeCompare(AudioService.displayName(b).toLowerCase());
        outputDevices = devices.filter(node => node.isSink).sort(byName);
        inputDevices = devices.filter(node => !node.isSink).sort(byName);

        // deviceRevision also bumps on app streams, so re-read cards only when the device set changes
        const key = devices.filter(node => !node.isStream).map(node => node.name).sort().join("\n");
        if (key === deviceSetKey)
            return;
        deviceSetKey = key;
        AudioService.refreshCards();
    }

    Component.onCompleted: {
        AudioService.addRef();
        AudioService.queryMonoSetting(() => {});
        updateDeviceList();
    }
    Component.onDestruction: AudioService.removeRef()

    Connections {
        target: AudioService
        function onDeviceRevisionChanged() {
            root.updateDeviceList();
        }
    }

    Connections {
        target: SettingsData
        function onAudioShowStreamDevicesChanged() {
            root.updateDeviceList();
        }
    }

    Connections {
        target: AudioService
        function onWireplumberReloadStarted() {
            root.isReloadingAudio = true;
        }
        function onWireplumberReloadCompleted(success) {
            Qt.callLater(() => {
                delayTimer.start();
            });
        }
        function onDeviceAliasChanged(nodeName, newAlias) {
            root.updateDeviceList();
        }
    }

    Timer {
        id: delayTimer
        interval: Timing.hold
        repeat: false
        onTriggered: {
            root.isReloadingAudio = false;
            root.updateDeviceList();
        }
    }

    ConfirmDialogOverlay {
        id: disableCardConfirm
        parent: root.parentModal?.dialogHostFor(root) ?? root
    }

    SettingsPage {
        id: mainColumn

        SettingsDeferred {
            SettingsCard {
                tab: "audio"
                tags: ["audio", "device", "output", "speaker", "balance"]
                title: I18n.tr("Output devices")
                settingKey: "audioOutputDevices"
                iconName: "volume_up"

                SettingsVolumeRow {
                    title: I18n.tr("Volume")
                    glyph: AudioService.volumeIconName(AudioService.sink)
                    visible: !!AudioService.sink?.audio
                    maximum: AudioService.sinkMaxVolume
                    volume: root.volumeOf(AudioService.sink)
                    muted: AudioService.sink?.audio?.muted ?? false
                    onVolumeMoved: newValue => {
                        root.setVolume([AudioService.sink], newValue);
                        AudioService.playVolumeChangeSoundIfEnabled();
                    }
                    onMuteToggled: root.setMuted([AudioService.sink], !muted)
                }

                AudioDeviceList {
                    devices: root.outputDevices
                    onRenameRequested: device => root.openRenameDialog(device, "output")
                    onDisableRequested: card => root.confirmDisableCard(card)
                }

                SettingsRow {
                    visible: AudioService.disabledOutputCards.length > 0
                    clickable: true
                    title: I18n.tr("Disabled (%1)", "count of disabled audio output cards").arg(AudioService.disabledOutputCards.length)
                    titleColor: SettingsMetrics.mutedTextColor
                    onClicked: root.showDisabledOutputCards = !root.showDisabledOutputCards

                    DIcon {
                        anchors.verticalCenter: parent?.verticalCenter
                        name: root.showDisabledOutputCards ? "expand_less" : "expand_more"
                        size: Theme.iconSizeMedium
                        color: SettingsMetrics.mutedTextColor
                    }
                }

                Repeater {
                    model: root.showDisabledOutputCards ? AudioService.disabledOutputCards : []

                    delegate: SettingsRow {
                        required property var modelData

                        title: modelData.cardDescription
                        singleLineTitle: true
                        iconName: "speaker"
                        iconBox: true
                        iconBoxColor: SettingsMetrics.controlColor
                        iconBoxIconColor: SettingsMetrics.mutedTextColor

                        DButton {
                            anchors.verticalCenter: parent?.verticalCenter
                            buttonHeight: Theme.buttonHeightXS
                            variant: "tonal"
                            text: I18n.tr("Enable", "audio settings button that turns a disabled sound card back on")
                            onClicked: AudioService.setCardProfile(modelData.cardName, modelData.profile, (ok, message) => {
                                if (!ok)
                                    ToastService.showToast(message, ToastService.levelError);
                            })
                        }
                    }
                }
            }
        }

        SettingsDeferred {
            SettingsCard {
                tab: "audio"
                tags: ["audio", "device", "input", "microphone"]
                title: I18n.tr("Input devices")
                settingKey: "audioInputDevices"
                iconName: "mic"

                SettingsVolumeRow {
                    title: I18n.tr("Volume")
                    glyph: muted ? "mic_off" : "mic"
                    visible: !!AudioService.source?.audio
                    volume: root.volumeOf(AudioService.source)
                    muted: AudioService.source?.audio?.muted ?? false
                    onVolumeMoved: newValue => root.setVolume([AudioService.source], newValue)
                    onMuteToggled: root.setMuted([AudioService.source], !muted)
                }

                AudioDeviceList {
                    isInput: true
                    devices: root.inputDevices
                    onRenameRequested: device => root.openRenameDialog(device, "input")
                }
            }
        }

        // [patch lokal] per-app volume di Settings
        SettingsDeferred {
            SettingsCard {
                tab: "audio"
                tags: ["audio", "application", "playback", "mixer", "volume", "system"]
                title: I18n.tr("Per-app volume")
                settingKey: "audioAppVolumes"
                iconName: "graphic_eq"

                // Always shown: system sounds only open a stream while one is playing
                SettingsVolumeRow {
                    title: I18n.tr("System sounds")
                    glyph: "notifications"
                    canMute: false
                    volume: Math.round(AudioService.notificationsVolume * 100)
                    onVolumeMoved: newValue => {
                        AudioService.notificationsVolume = newValue / 100;
                        CacheData.set("systemSoundVolume", newValue / 100);
                    }
                }

                Repeater {
                    model: ScriptModel {
                        values: root.playbackGroups
                    }

                    delegate: SettingsVolumeRow {
                        required property var modelData
                        readonly property var streams: root.playbackStreams.filter(node => root.streamKey(node) === root.streamKey(modelData))
                        readonly property string mediaName: modelData?.properties?.["media.name"] || ""
                        readonly property string appId: root.streamAppId(modelData)

                        title: AudioService.displayName(modelData)
                        subtitle: mediaName !== title ? mediaName : ""
                        glyph: muted ? "volume_off" : "graphic_eq"
                        imageSource: appId !== "" ? DesktopService.resolveIconPath(appId) : ""
                        volume: root.volumeOf(modelData)
                        muted: streams.length > 0 && streams.every(node => node.audio?.muted)
                        onVolumeMoved: newValue => {
                            root.setVolume(streams, newValue);
                            AudioService.playVolumeChangeSoundIfEnabled();
                        }
                        onMuteToggled: root.setMuted(streams, !muted)
                    }
                }
            }
        }

        SettingsDeferred {
            SettingsCard {
                tab: "audio"
                tags: ["audio", "advanced"]
                title: I18n.tr("Advanced")
                settingKey: "audioAdvanced"
                iconName: "tune"

                SettingsToggleRow {
                    tab: "audio"
                    tags: ["audio", "accessibility", "mono"]
                    settingKey: "audioMono"
                    text: I18n.tr("Mono Audio", "Audio settings: mono audio toggle")
                    description: I18n.tr("Mix all stereo content into a single channel", "Audio settings mono description")
                    enabled: AudioService.monoSettingSupported
                    checked: SettingsData.audioMono
                    onToggled: checked => {
                        SettingsData.set("audioMono", checked);
                        AudioService.setMonoSetting(checked, (ok, message) => {
                            if (!ok) {
                                SettingsData.set("audioMono", !checked);
                            }
                        });
                    }
                }

                SettingsToggleRow {
                    tab: "audio"
                    tags: ["audio", "virtual", "stream", "obs", "loopback", "device", "sink"]
                    settingKey: "audioShowStreamDevices"
                    text: I18n.tr("Show virtual devices")
                    checked: SettingsData.audioShowStreamDevices
                    onToggled: checked => SettingsData.set("audioShowStreamDevices", checked)
                }

                SettingsRow {
                    visible: SessionService.systemctlCommandAvailable && !AudioService.freebsdAudio
                    title: I18n.tr("Restart audio system", "audio settings row, restarts PipeWire and WirePlumber")
                    subtitle: I18n.tr("Use when devices stop switching. Sound and microphone cut out briefly.", "audio settings row description for restarting the audio system")

                    DButton {
                        anchors.verticalCenter: parent?.verticalCenter
                        buttonHeight: Theme.buttonHeightXS
                        variant: "tonal"
                        enabled: !AudioService.audioSystemRestarting
                        text: I18n.tr("Restart")
                        onClicked: AudioService.restartAudioSystem()
                    }
                }
            }
        }
    }

    Rectangle {
        id: loadingOverlay
        anchors.fill: parent
        color: Theme.withAlpha(Theme.hostSurface, 0.9)
        visible: root.isReloadingAudio || AudioService.audioSystemRestarting
        z: 100

        Column {
            anchors.centerIn: parent
            spacing: Theme.spacingL

            DLoadingIndicator {
                contained: true
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Column {
                spacing: Theme.spacingS
                anchors.horizontalCenter: parent.horizontalCenter

                StyledText {
                    text: I18n.tr("Restarting audio system...", "Loading overlay while WirePlumber restarts")
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    text: I18n.tr("This may take a few seconds", "Loading overlay subtitle")
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    SettingsRenameDialog {
        id: renameDialog
        parent: root.parentModal?.dialogHostFor(root) ?? root
        title: I18n.tr("Set custom device name")
        supportingText: root.editingDevice?.name ?? ""
        labelText: I18n.tr("Custom name")
        leftIconName: root.editingDeviceType === "input" ? "mic" : "speaker"
        onAccepted: name => root.saveDeviceName(name)

        aboveField: StyledText {
            visible: AudioService.hasDeviceAlias(root.editingDevice?.name ?? "")
            text: I18n.tr("Original: %1", "Shows the original device name before renaming").arg(AudioService.originalName(root.editingDevice))
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            width: parent.width
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
        }

        belowField: StyledText {
            width: parent.width
            text: I18n.tr("Press Enter and the audio system will restart to apply the change", "Audio device rename dialog hint")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignLeft
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Settings.Widgets

// [patch lokal] Headless desktop for Sunshine. It belongs to a second compositor, so it is never among this one's outputs.
Column {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    readonly property string helper: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-sunshine-virtual"
    property bool available: false
    property bool busy: false
    property bool running: false
    property bool streamed: false

    function setRunning(on) {
        busy = true;
        Proc.runCommand("sunshine-virtual-set", [helper, on ? "on" : "off"], (out, exitCode) => {
            busy = false;
            if (exitCode !== 0)
                ToastService.showError(on ? I18n.tr("Failed to start the virtual session") : I18n.tr("Failed to stop the virtual session"));
        }, 0, 30000, root);
    }

    visible: available

    Component.onCompleted: Proc.runCommand("sunshine-virtual-status", [helper, "status"], (out, exitCode) => available = exitCode === 0, 0, 5000, root)

    FileView {
        path: root.available ? (Quickshell.env("XDG_RUNTIME_DIR") || "") + "/sunshine-virtual.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const state = JSON.parse(text());
                root.running = state.running;
                root.streamed = state.streamed;
            } catch (e) {} // caught mid-write, the next change event has the full text
        }
    }

    SettingsCard {
        width: parent.width
        title: "HEADLESS-1"

        SettingsRow {
            iconName: root.running ? "desktop_windows" : "desktop_access_disabled"
            iconColor: root.running ? Theme.primary : Theme.surfaceVariantText
            title: I18n.tr("Virtual session")
            subtitle: {
                if (!root.running)
                    return I18n.tr("A separate desktop for Sunshine with its own apps, mouse and keyboard");
                if (root.streamed)
                    return I18n.tr("Sunshine is using this display");
                return I18n.tr("To stream it, set Display Id to %1 in Sunshine").arg("HEADLESS-1");
            }
            trailingBadge: root.running ? "" : I18n.tr("Disabled")
        }

        SettingsToggleRow {
            text: I18n.tr("Enabled")
            description: root.running ? I18n.tr("Turning it off closes the apps inside it") : ""
            enabled: !root.busy
            toggling: root.busy
            checked: root.running
            onToggled: checked => root.setRunning(checked)
        }
    }
}

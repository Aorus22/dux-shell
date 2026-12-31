pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Settings.Widgets
import qs.DCommon.Widgets
import "../../Common/ConnectionEditor.js" as CE

SettingsCard {
    id: root

    settingKey: "networkRouting"
    tags: ["internet", "routing", "smb", "lan", "wifi", "ethernet", "nmcli"]
    readonly property int pathRevision: NetworkPaths.revision
    onPathRevisionChanged: {
        if (uuid && !saving && !patch)
            selectProfile(uuid);
    }
    property var profiles: []
    property string uuid: ""
    property var settings: null
    property string role: "keep"
    property string message: ""
    property bool saving: false
    property int routeCheck: 0
    property bool checkingInternet: false
    property bool editing: false
    readonly property string savedRole: CE.routingRole(settings?.ipv4 ?? {})
    readonly property var roles: ["keep", ...["primary", "backup", "local", "auto"].filter(r => r !== savedRole)]
    property string sessions: ""
    readonly property string host: address.value.trim()
    readonly property bool automatic: !!settings?.ipv4 && (settings.ipv4.method ?? "auto") === "auto"
    readonly property var direct: (settings?.ipv4?.["route-data"] ?? []).filter(r => r.prefix === 32 && !r["next-hop"] && (!r.type || r.type === "unicast")).map(r => r.dest)
    readonly property var draft: automatic ? CE.routingDraft(settings, role, "", false) : null
    readonly property var patch: draft ? CE.settingsDiff(settings, draft) : null
    readonly property var added: automatic && host ? CE.routingDraft(settings, "keep", host, false) : null
    readonly property bool canAdd: !!added && !direct.includes(host) && !saving
    readonly property string internetStatus: {
        if (checkingInternet)
            return I18n.tr("Checking…");
        if (!NetworkService.connectivityCheckEnabled)
            return I18n.tr("Not checked");
        switch (NetworkService.connectivity) {
        case "full":
            return I18n.tr("Connected");
        case "limited":
            return I18n.tr("Limited connectivity", "connected to a network without internet access");
        case "none":
            return I18n.tr("Disconnected");
        case "portal":
            return I18n.tr("Sign-in required");
        default:
            return I18n.tr("Unknown");
        }
    }
    readonly property var labels: ({
        "auto": I18n.tr("Automatic"),
        "primary": I18n.tr("Preferred"),
        "backup": I18n.tr("Backup"),
        "local": I18n.tr("Local only"),
        "custom": I18n.tr("Custom")
    })

    function selectProfile(id) {
        editing = false;
        uuid = id;
        settings = null;
        message = "";
        role = "keep";
        address.value = "";
        NetworkService.getConnection(id, false, response => {
            if (uuid !== id)
                return;
            if (response.error) {
                message = String(response.error);
                return;
            }
            settings = response.result;
        });
    }

    // "Wi-Fi" or "LAN" reads better than the kernel's interface name
    function adapterLabel(summary) {
        const device = summary.split(" · ")[0];
        const same = NetworkPaths.links.filter(l => l.type === NetworkPaths.links.find(o => o.device === device)?.type);
        if (same.length !== 1)
            return device;
        return same[0].type === "802-11-wireless" ? I18n.tr("Wi-Fi") : I18n.tr("LAN");
    }

    function refresh() {
        if (!smb.running)
            smb.running = true;
        routeCheck++;
    }

    function checkInternet() {
        refresh();
        if (!NetworkService.connectivitySupported || !NetworkService.connectivityCheckEnabled)
            return;
        checkingInternet = true;
        NetworkService.checkConnectivity(() => checkingInternet = false);
    }

    function addRoute() {
        if (canAdd)
            commit(added, () => {
                editing = false;
                address.value = "";
            });
    }

    function removeRoute(ip) {
        const next = CE.routingDraft(settings, "keep", ip, true);
        if (!next) {
            message = I18n.tr("Edit this route in Connections.");
            return;
        }
        commit(next, null);
    }

    function commit(next, done) {
        const changes = CE.settingsDiff(settings, next);
        if (!changes || saving)
            return;
        saving = true;
        message = "";
        const id = uuid;
        NetworkService.getConnection(id, false, current => {
            if (current.error || !CE.deepEqual(current.result?.ipv4, settings.ipv4) || !CE.deepEqual(current.result?.ipv6, settings.ipv6)) {
                saving = false;
                message = current.error || I18n.tr("Profile changed. Reopen the page before saving.");
                return;
            }
            NetworkService.updateConnection(id, changes, true, response => {
                saving = false;
                if (response.error) {
                    message = String(response.error);
                    return;
                }
                settings = next;
                if (done)
                    done();
                message = I18n.tr("Saved. Reconnect to apply.");
                NetworkPaths.refresh();
                refresh();
            });
        });
    }

    Component.onCompleted: {
        refresh();
        NetworkService.listConnections(response => {
            if (response.error) {
                message = String(response.error);
                return;
            }
            profiles = (response.result ?? []).filter(p => p.canModify && !p.controller && p.uuid !== NetworkService.hotspotUuid && ["802-3-ethernet", "802-11-wireless"].includes(p.type));
            const first = profiles.find(p => p.active && p.type === "802-3-ethernet") ?? profiles.find(p => p.active) ?? profiles[0];
            if (first)
                selectProfile(first.uuid);
        });
    }

    component Lookup: Process {
        id: query
        property string ip
        signal result(string summary)
        command: ["ip", "-j", "-4", "route", "get", ip]
        stdout: StdioCollector {
            onStreamFinished: query.result(CE.routeSummary(text) || I18n.tr("No route"))
        }
    }

    readonly property Process smb: Process {
        command: ["ss", "-Htn", "state", "established", "dport", "=", ":445"]
        stdout: StdioCollector {
            onStreamFinished: root.sessions = CE.smbEndpoints(text).join("\n")
        }
    }

    SettingsRow {
        visible: NetworkService.connectivitySupported
        title: I18n.tr("Internet access")
        subtitle: root.internetStatus
        DButton {
            visible: NetworkService.connectivity === "portal" && NetworkService.connectivityCheckEnabled
            text: I18n.tr("Log in to network", "captive portal: open the login page")
            iconName: "login"
            onClicked: NetworkService.openCaptivePortal()
        }
        DButton {
            text: I18n.tr("Check now")
            enabled: !root.checkingInternet && NetworkService.connectivityCheckEnabled
            onClicked: root.checkInternet()
        }
    }
    SettingsDropdownRow {
        settingKey: "networkConnectivityCheck"
        tags: ["connectivity", "captive portal", "portal", "internet", "login"]
        text: I18n.tr("Internet check")
        visible: NetworkService.connectivitySupported && NetworkService.connectivityCheckAvailable
        options: [I18n.tr("Automatically"), I18n.tr("Never")]
        optionValues: ["auto", "never"]
        currentValue: NetworkService.connectivityCheckEnabled ? "auto" : "never"
        onValueChanged: value => {
            const enabled = value === "auto";
            if (enabled !== NetworkService.connectivityCheckEnabled)
                NetworkService.setConnectivityCheckEnabled(enabled, response => {
                    if (response.error)
                        resync();
                });
        }
    }
    SettingsRow {
        visible: root.sessions !== ""
        title: I18n.tr("SMB")
        subtitle: root.sessions
    }
    SettingsDropdownRow {
        enabled: !root.saving
        text: I18n.tr("Profile")
        options: root.profiles.map(p => root.profiles.some(other => other.id === p.id && other.uuid !== p.uuid) ? p.id + " · " + (p.device || p.uuid.slice(0, 6)) : p.id)
        optionValues: root.profiles.map(p => p.uuid)
        currentValue: root.uuid
        onValueChanged: value => {
            if (value && value !== root.uuid)
                root.selectProfile(value);
        }
    }
    SettingsDropdownRow {
        enabled: root.automatic && !root.saving
        text: I18n.tr("Internet priority")
        description: !root.automatic && root.settings ? I18n.tr("Edit static IP settings in Connections.") : ""
        options: root.roles.map(r => root.labels[r === "keep" ? root.savedRole : r])
        optionValues: root.roles
        currentValue: root.role
        onValueChanged: value => {
            root.role = value;
            root.message = "";
        }
    }
    SettingsRow {
        visible: !!root.patch || root.message !== ""
        title: root.message || I18n.tr("Unsaved changes")
        subtitle: root.role === "keep" ? "" : root.role === "local" ? I18n.tr("Ignore automatic DNS and routes.") : I18n.tr("Use automatic DNS and routes.")
        DButton {
            visible: !!root.patch
            text: I18n.tr("Save")
            enabled: !root.saving
            onClicked: root.commit(root.draft, () => root.role = "keep")
        }
    }
    SettingsRow {
        title: I18n.tr("Device routes")
        subtitle: root.direct.length || root.editing ? "" : I18n.tr("None")
        DActionButton {
            iconName: root.editing ? "close" : "add"
            tooltipText: root.editing ? I18n.tr("Cancel") : I18n.tr("Add route")
            enabled: root.automatic && !root.saving
            onClicked: {
                root.editing = !root.editing;
                address.value = "";
                if (root.editing)
                    address.focusField();
            }
        }

        // One inset box, so the devices read as a list that belongs to this row
        body: SettingsGroup {
            visible: root.direct.length > 0 || root.editing
            height: visible ? implicitHeight : 0
            slotColor: SettingsMetrics.controlColor

            Repeater {
                model: root.direct
                delegate: SettingsRow {
                    id: route

                    required property string modelData
                    property string path: ""
                    readonly property int check: root.routeCheck

                    function look() {
                        if (!routeLookup.running)
                            routeLookup.running = true;
                    }

                    onCheckChanged: look()
                    Component.onCompleted: look()

                    title: modelData
                    subtitle: deleteButton.confirming ? I18n.tr("Confirm Delete") : path ? root.adapterLabel(path) : ""
                    iconName: "computer"

                    readonly property Lookup routeLookup: Lookup {
                        ip: route.modelData
                        onResult: summary => route.path = summary
                    }

                    SettingsDeleteButton {
                        id: deleteButton
                        enabled: !root.saving
                        onDeleteRequested: root.removeRoute(route.modelData)
                    }
                }
            }
            SettingsTextFieldRow {
                id: address
                visible: root.editing
                enabled: !root.saving
                text: I18n.tr("IPv4 address")
                description: root.direct.includes(root.host) ? I18n.tr("Already in the list") : ""
                placeholderText: "192.168.1.200"
                isError: !!root.host && !root.canAdd && !root.saving
                onValueEdited: root.message = ""
                onAccepted: root.addRoute()
                actions: DActionButton {
                    iconName: "check"
                    tooltipText: I18n.tr("Add route")
                    enabled: root.canAdd
                    onClicked: root.addRoute()
                }
            }
        }
    }
}

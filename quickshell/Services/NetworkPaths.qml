pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import qs.Common
import "../Common/ConnectionEditor.js" as CE

Singleton {
    id: root

    property bool busy: false
    property string message: ""
    property string host: ""
    property var hosts: []
    property var links: []
    property string internetDevice: ""
    property string fileDevice: ""
    property int revision: 0
    property var pending: []
    property string expected: ""
    property int retries: 0
    readonly property Timer routeRetry: Timer {
        interval: 1000
        onTriggered: root.verify()
    }
    property bool internet: false

    function read(callback) {
        NetworkService.listConnections(reply => {
            if (reply.error)
                return finish(reply.error);
            const active = (reply.result ?? []).filter(p => p.active && p.device && p.canModify && !p.controller && p.uuid !== NetworkService.hotspotUuid && ["802-3-ethernet", "802-11-wireless"].includes(p.type));
            const result = [];
            function next() {
                const p = active.shift();
                if (!p)
                    return callback(result);
                NetworkService.getConnection(p.uuid, false, response => {
                    if (response.error)
                        return finish(response.error);
                    result.push({uuid: p.uuid, device: p.device, type: p.type, settings: response.result});
                    next();
                });
            }
            next();
        });
    }

    function refresh() {
        if (busy)
            return;
        busy = true;
        message = "";
        expected = "";
        read(items => {
            links = items;
            const ips = [];
            for (const item of items)
                for (const ip of CE.directHosts(item.settings))
                    if (!ips.includes(ip))
                        ips.push(ip);
            hosts = ips;
            if (!host)
                host = ips[0] ?? "";
            verify();
        });
    }

    function choose(device, forInternet) {
        if (busy || (!forInternet && !CE.isValidIp(host, 4)))
            return;
        busy = true;
        message = "";
        internet = forInternet;
        expected = device;
        retries = 15;
        read(items => {
            const target = items.find(item => item.device === device);
            if (!target)
                return finish(I18n.tr("Connection unavailable"));
            const changes = [];
            for (const item of [target].concat(items.filter(i => i !== target))) {
                const patch = CE.pathChange(item.settings, forInternet, item === target, host);
                if (!patch)
                    return finish(I18n.tr("Check the IP settings in Advanced."));
                if (item === target || Object.keys(patch).length)
                    changes.push({uuid: item.uuid, device: item.device, patch});
            }
            pending = changes;
            applyNext();
        });
    }

    function applyNext() {
        const item = pending.shift();
        if (!item) {
            revision++;
            return verify();
        }
        function reapply() {
            root.reapplyProcess.command = ["nmcli", "device", "reapply", item.device];
            root.reapplyProcess.running = true;
        }
        if (!Object.keys(item.patch).length)
            return reapply();
        NetworkService.updateConnection(item.uuid, item.patch, true, response => {
            if (response.error)
                return finish(response.error);
            reapply();
        });
    }

    readonly property Process reapplyProcess: Process {
        onExited: (code, status) => {
            if (code !== 0)
                return root.finish(I18n.tr("Reconnect the selected network to apply saved settings."));
            root.applyNext();
        }
    }

    function verify() {
        if (!host)
            fileDevice = "";
        query.address = "1.1.1.1";
        query.forInternet = true;
        query.running = true;
    }

    readonly property Process query: Process {
        property string address
        property bool forInternet
        command: ["ip", "-j", "-4", "route", "get", address]
        stdout: StdioCollector {
            onStreamFinished: {
                const device = CE.routeSummary(text).split(" · ")[0];
                if (root.query.forInternet) {
                    root.internetDevice = device;
                    if (CE.isValidIp(root.host, 4)) {
                        Qt.callLater(root.queryFile);
                        return;
                    }
                } else {
                    root.fileDevice = device;
                }
                const actual = root.internet ? root.internetDevice : root.fileDevice;
                if (root.expected && root.expected !== actual) {
                    if (root.retries > 0) {
                        root.retries--;
                        root.routeRetry.restart();
                        return;
                    }
                    root.finish(I18n.tr("No route through %1. Check the connection and retry.").arg(root.expected));
                    return;
                }
                root.finish("");
            }
        }
    }

    function queryFile() {
        query.address = host;
        query.forInternet = false;
        query.running = true;
    }

    function finish(error) {
        expected = "";
        message = error || "";
        pending = [];
        busy = false;
    }
}

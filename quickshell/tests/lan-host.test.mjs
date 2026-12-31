import assert from "node:assert/strict";
import test from "node:test";
import { loadScript } from "./qml-script.mjs";

const CE = loadScript(new URL("../Common/ConnectionEditor.js", import.meta.url));

test("LAN preset preserves other routes and adds a direct host route only once", () => {
    const route = {dest: "10.0.0.0", prefix: 8, "next-hop": "192.168.1.1", table: 100};
    const src = {method: "auto", "route-data": [route]};
    const result = CE.lanHostPreset(src, " 192.168.1.200 ");
    assert.equal(src["route-data"].length, 1);
    assert.deepEqual(JSON.parse(JSON.stringify(result)), {
        method: "auto", "route-data": [route, {dest: "192.168.1.200", prefix: 32}],
        "route-metric": 900, "never-default": true, "ignore-auto-dns": true,
        "ignore-auto-routes": true, "may-fail": false
    });
    assert.deepEqual(CE.lanHostPreset(result, "192.168.1.200"), result);
});

test("invalid destinations and conflicting routes leave the draft untouched", () => {
    for (const ip of ["", "192.168.1.256", "127.0.0.1", "224.0.0.1", "10.0.0.0/8"])
        assert.equal(CE.lanHostPreset({}, ip), null);
    const route = {dest: "192.168.1.200", prefix: 32, "next-hop": "192.168.1.1"};
    assert.equal(CE.lanHostPreset({"route-data": [route]}, route.dest), null);
    assert.equal(CE.lanHostPreset({method: "manual"}, route.dest), null);
});

test("changing internet roles can restore an isolated LAN profile without enabling disabled IPv6", () => {
    const source = {ipv4: CE.lanHostPreset({method: "auto"}, "192.168.1.200"), ipv6: {method: "disabled"}};
    const primary = CE.routingDraft(source, "primary", "", false);
    assert.equal(CE.routingRole(primary.ipv4), "primary");
    assert.equal(primary.ipv4["never-default"], false);
    assert.equal(primary.ipv4["route-metric"], 50);
    assert.equal(primary.ipv4["ignore-auto-dns"], false);
    assert.equal(primary.ipv4["ignore-auto-routes"], false);
    assert.equal(CE.routingRole(source.ipv4), "local");
    assert.equal(CE.settingsDiff(source, primary).ipv6, undefined);
    assert.equal(CE.settingsDiff(source, primary).ipv4["route-data"], undefined);
});

test("route-only changes preserve internet settings, custom routes and disabled methods", () => {
    const src = {ipv4: {method: "auto", "route-metric": 713}, ipv6: {method: "auto"}};
    const added = CE.routingDraft(src, "keep", "192.168.1.200", false);
    assert.deepEqual(Object.keys(CE.settingsDiff(src, added).ipv4), ["route-data"]);
    const removed = CE.routingDraft(added, "keep", "192.168.1.200", true);
    assert.equal(removed.ipv4["route-data"].length, 0);
    added.ipv4["route-data"][0].table = 101;
    assert.equal(CE.routingDraft(added, "keep", "192.168.1.200", true), null);
    assert.equal(CE.routingDraft({ipv4: {method: "manual"}}, "primary", "", false), null);
    const local = CE.routingDraft(src, "local", "", false);
    assert.equal(local.ipv6["never-default"], true);
    assert.equal(CE.routingDraft(local, "backup", "", false).ipv6["route-metric"], 950);
});

test("active route and SMB snapshots distinguish the source address from the destination", () => {
    assert.equal(CE.routeSummary('[{"dev":"eth0","prefsrc":"192.168.1.5"}]'), "eth0 · 192.168.1.5");
    assert.equal(CE.routeSummary(""), "");
    const line = "0 0 192.168.1.5:41716 192.168.1.200:445";
    assert.deepEqual([...CE.smbEndpoints(line + "\n" + line)], ["192.168.1.5 → 192.168.1.200"]);
    assert.equal(CE.smbEndpoints("").length, 0);
});

test("switching internet restores DHCP routing without moving the file server", () => {
    const eth = {ipv4: CE.lanHostPreset({method: "auto"}, "192.168.1.200"), ipv6: {method: "disabled"}};
    const patch = CE.pathChange(eth, true, true, "");
    assert.equal(patch.ipv4["never-default"], false);
    assert.equal(patch.ipv4["route-metric"], 50);
    assert.equal(patch.ipv4["route-data"], undefined);
    assert.equal(patch.ipv6, undefined);
    const wifi = {ipv4: {method: "auto", "route-metric": 50}};
    assert.equal(CE.pathChange(wifi, true, false, "").ipv4["route-metric"], 950);
});

test("switching file server moves only its direct route", () => {
    const host = "192.168.1.200";
    const eth = {ipv4: CE.lanHostPreset({method: "auto"}, host)};
    const wifi = {ipv4: {method: "auto", "route-metric": 50}};
    const add = CE.pathChange(wifi, false, true, host);
    assert.deepEqual(Object.keys(add.ipv4), ["route-data"]);
    assert.equal(CE.directHosts(add)[0], host);
    assert.equal(CE.pathChange(eth, false, false, host).ipv4["route-data"].length, 0);
    assert.equal(CE.pathChange(wifi, false, true, "bad"), null);
});

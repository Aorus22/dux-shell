import assert from "node:assert/strict";
import test from "node:test";
import { loadScript } from "./qml-script.mjs";

const state = loadScript(new URL("../Services/Compositor/WindowState.js", import.meta.url));
const plain = value => JSON.parse(JSON.stringify(value));

const window = (id, appId, title, extra = {}) => ({
    id: String(id), title, appId, output: "A", x: 0, y: 0, width: 10, height: 10, minimized: false, omnipresent: false, ...extra
});
const snapshot = (...windowLists) => ({
    focusedOutput: "A",
    workspaces: windowLists.map((windows, i) => ({ index: i + 1, name: "ws" + (i + 1), active: i === 0, windows }))
});
const shownTitles = (toplevels, snap, screen) => plain(state.filterToplevels(toplevels, state.validate(snap), screen)).map(t => t.title);

test("a snapshot is refused whole when the compositor and the shell disagree on its shape", () => {
    assert.equal(state.parse("not json"), null);
    assert.equal(state.parse('{"error":"state unavailable"}'), null);
    assert.equal(state.validate(snapshot([window("0x1", "a", "t")])), null);
    assert.equal(state.validate(snapshot([window(1, "a", "t")], [window(1, "a", "t")])), null, "one window on two workspaces");
    const everywhere = window(1, "a", "t", { omnipresent: true });
    assert.equal(state.validate(snapshot([everywhere], [everywhere])).workspaces.length, 2);
    const twoActive = snapshot([], []);
    twoActive.workspaces[1].active = true;
    assert.equal(state.validate(twoActive), null);
});

test("same-app windows from another workspace never take the visible window's slot", () => {
    const snap = snapshot([window(1, "browser", "here")], [window(2, "browser", "there"), window(3, "editor", "x")]);
    const toplevels = [{ appId: "browser", title: "there" }, { appId: "browser", title: "here" }, { appId: "editor", title: "x" }];
    assert.deepEqual(shownTitles(toplevels, snap, ""), ["here"]);
});

test("a title that changed after the snapshot still counts as the workspace's window", () => {
    const snap = snapshot([window(1, "browser", "old title")]);
    assert.deepEqual(shownTitles([{ appId: "browser", title: "new title" }], snap, "A"), ["new title"]);
});

test("each screen keeps its own windows, plus those without an output yet", () => {
    const snap = snapshot([window(1, "a", "onA"), window(2, "b", "onB", { output: "B" }), window(3, "c", "new", { output: "" })]);
    const toplevels = ["onA", "onB", "new"].map((title, i) => ({ appId: "abc"[i], title }));
    assert.deepEqual(shownTitles(toplevels, snap, "A"), ["onA", "new"]);
    assert.deepEqual(shownTitles(toplevels, snap, "B"), ["onB", "new"]);
    assert.deepEqual(shownTitles(toplevels, snap, ""), ["onA", "onB", "new"]);
});

test("shell windows are not in the snapshot and are matched by screen alone", () => {
    const settings = { appId: "dev.duxlabs.shell", title: "Settings", screens: [{ name: "B" }] };
    assert.deepEqual(shownTitles([settings], snapshot([]), "A"), []);
    assert.deepEqual(shownTitles([settings], snapshot([]), "B"), ["Settings"]);
});

test("the filter signature ignores what filtering ignores", () => {
    const before = state.filterSignature(state.validate(snapshot([window(1, "a", "t")], [])));
    const moved = snapshot([window(1, "a", "t", { x: 50, minimized: true, focused: true })], [window(2, "b", "other workspace")]);
    assert.equal(state.filterSignature(state.validate(moved)), before);
    assert.notEqual(state.filterSignature(state.validate(snapshot([window(1, "a", "renamed")], []))), before);

    const listed = ids => state.filterSignature(state.validate(snapshot(ids.map(id => window(id, "a", "t" + id)), [])));
    assert.equal(listed([2, 1]), listed([1, 2]));
});

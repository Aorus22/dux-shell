import assert from "node:assert/strict";
import test from "node:test";
import { loadScript } from "./qml-script.mjs";

const styleLayout = loadScript(new URL("../Modules/ControlCenter/utils/styleLayout.js", import.meta.url));

const USER_WIDGETS = [
    { id: "user", enabled: true, w: 4.5, h: 1, col: 0, row: 0 },
    { id: "settings", enabled: true, w: 1, h: 1, small: true, col: 5, row: 8 },
    { id: "lock", enabled: true, w: 1, h: 1, small: true, col: 3, row: 8 },
    { id: "power", enabled: true, w: 1, h: 1, small: true, col: 4, row: 8 },
    { id: "brightnessSlider", enabled: true, w: 6, h: 1, small: true, col: 0, row: 1 },
    { id: "volumeSlider", enabled: true, w: 6, h: 1, small: true, col: 0, row: 2 },
    { id: "wifi", enabled: true, w: 3, h: 1, col: 0, row: 3, small: false },
    { id: "bluetooth", enabled: true, w: 3, h: 1, col: 0, row: 4, small: false },
    { id: "audioOutput", enabled: true, w: 3, h: 1, col: 0, row: 5, small: false },
    { id: "audioInput", enabled: true, w: 3, h: 1, col: 0, row: 6, small: false },
    { id: "darkMode", enabled: true, w: 3, h: 1, col: 3, row: 3 },
    { id: "nightMode", enabled: true, w: 3, h: 1, col: 3, row: 4 },
    { id: "doNotDisturb", enabled: true, w: 3, h: 1, col: 3, row: 5 },
    { id: "idleInhibitor", enabled: true, w: 3, h: 1, col: 3, row: 6 },
    { id: "battery", enabled: true, w: 3, h: 1, col: 0, row: 7, small: false },
    { id: "edit", enabled: true, w: 1, h: 1, small: true, col: 2, row: 8 },
    { id: "builtin_vpn", enabled: true, w: 3, h: 1, col: 3, row: 7 }
];

const DEFAULT_WIDGETS = [
    { id: "user", enabled: true, w: 5, h: 1 },
    { id: "settings", enabled: true, w: 1, h: 1, small: true },
    { id: "lock", enabled: true, w: 1, h: 1, small: true },
    { id: "power", enabled: true, w: 1, h: 1, small: true },
    { id: "brightnessSlider", enabled: true, w: 4, h: 1, small: true },
    { id: "volumeSlider", enabled: true, w: 4, h: 1, small: true },
    { id: "wifi", enabled: true, w: 4, h: 1 },
    { id: "bluetooth", enabled: true, w: 4, h: 1 },
    { id: "audioOutput", enabled: true, w: 4, h: 1 },
    { id: "audioInput", enabled: true, w: 4, h: 1 },
    { id: "darkMode", enabled: true, w: 2, h: 1 },
    { id: "nightMode", enabled: true, w: 2, h: 1 },
    { id: "doNotDisturb", enabled: true, w: 2, h: 1 },
    { id: "idleInhibitor", enabled: true, w: 2, h: 1 },
    { id: "battery", enabled: true, w: 4, h: 1 },
    { id: "diskUsage", enabled: true, w: 4, h: 1, instanceId: "disk1" },
    { id: "runningApps", enabled: true, w: 7, h: 1, small: true },
    { id: "edit", enabled: true, w: 1, h: 1, small: true }
];

function metricsFor(columns, extra = {}) {
    const gap = 8;
    const tileHeight = 56;
    return Object.assign({
        columns,
        width: columns * tileHeight + (columns - 1) * gap,
        gap,
        tileHeight,
        smallRowHeight: 40,
        iconBoxSize: 40,
        cardPadding: 8,
        sectionHeaderHeight: 20,
        cardRadius: 16,
        mirror: false
    }, extra);
}

function rectsOverlap(a, b) {
    return a.x < b.x + b.w - 0.5 && b.x < a.x + a.w - 0.5 && a.y < b.y + b.h - 0.5 && b.y < a.y + a.h - 0.5;
}

function byId(items, layout, id) {
    const idx = items.findIndex(w => w.id === id);
    assert.ok(idx >= 0, `missing fixture widget ${id}`);
    return layout.slots[idx];
}

function assertValidLayout(items, layout, width, label) {
    assert.equal(layout.slots.length, items.length, `${label}: slot count mismatch`);
    for (let i = 0; i < layout.slots.length; i++) {
        const s = layout.slots[i];
        assert.ok(s, `${label}: slot ${i} (${items[i].id}) is missing`);
        assert.ok(s.x >= 0 && s.y >= 0, `${label}: slot ${items[i].id} has negative origin (${s.x},${s.y})`);
        assert.ok(s.w > 0 && s.h > 0, `${label}: slot ${items[i].id} has non-positive size`);
        assert.ok(s.x + s.w <= width + 1, `${label}: slot ${items[i].id} overflows width (${s.x + s.w} > ${width})`);
        assert.ok(s.y + s.h <= layout.totalHeight + 1, `${label}: slot ${items[i].id} overflows height (${s.y + s.h} > ${layout.totalHeight})`);
        for (let j = i + 1; j < layout.slots.length; j++) {
            const other = layout.slots[j];
            assert.ok(!rectsOverlap(s, other), `${label}: ${items[i].id} overlaps ${items[j].id}`);
        }
    }
    for (const frame of layout.frames) {
        assert.ok(frame.x >= 0 && frame.y >= 0, `${label}: frame ${frame.id} negative origin`);
        assert.ok(frame.x + frame.w <= width + 1, `${label}: frame ${frame.id} overflows width`);
        assert.ok(frame.y + frame.h <= layout.totalHeight + 1, `${label}: frame ${frame.id} overflows height`);
    }
}

test("custom styles lay out user custom 6-col config without overlap or mutation", () => {
    const snapshot = JSON.stringify(USER_WIDGETS);
    const m = metricsFor(6);
    for (const style of styleLayout.SUPPORTED_STYLES) {
        const layout = styleLayout.buildStyleLayout(style, USER_WIDGETS, m);
        assert.ok(layout, `${style} returned null`);
        assertValidLayout(USER_WIDGETS, layout, m.width, `${style}-user-6col`);
    }
    assert.equal(JSON.stringify(USER_WIDGETS), snapshot, "input widget list was mutated");
});

test("custom styles stay valid across 4, 6, 8 and 12 columns and default widgets", () => {
    for (const columns of [4, 6, 8, 12]) {
        const m = metricsFor(columns);
        for (const style of styleLayout.SUPPORTED_STYLES) {
            const layout = styleLayout.buildStyleLayout(style, DEFAULT_WIDGETS, m);
            assertValidLayout(DEFAULT_WIDGETS, layout, m.width, `${style}-default-${columns}col`);
        }
    }
});

test("each style produces a genuinely distinct structure on user config", () => {
    const m = metricsFor(6);
    const tahoe = styleLayout.buildStyleLayout("tahoe", USER_WIDGETS, m);
    const adwaita = styleLayout.buildStyleLayout("adwaita", USER_WIDGETS, m);
    assert.equal(styleLayout.isSupportedStyle("material"), false);
    assert.equal(styleLayout.buildStyleLayout("material", USER_WIDGETS, m), null);
    const paper = styleLayout.buildStyleLayout("paper", USER_WIDGETS, m);

    // Tahoe: user + actions share top header, grouped connectivity card (bare rows) opposite mixed-size toggles (2 compact + 2 wide).
    assert.equal(byId(USER_WIDGETS, tahoe, "user").y, 0);
    assert.ok(byId(USER_WIDGETS, tahoe, "user").w >= byId(USER_WIDGETS, tahoe, "user").h * 2);
    assert.ok(byId(USER_WIDGETS, tahoe, "lock").y < byId(USER_WIDGETS, tahoe, "wifi").y);
    assert.equal(byId(USER_WIDGETS, tahoe, "wifi").bare, true);
    assert.equal(byId(USER_WIDGETS, tahoe, "bluetooth").bare, true);
    assert.equal(byId(USER_WIDGETS, tahoe, "wifi").x, byId(USER_WIDGETS, tahoe, "bluetooth").x);
    assert.ok(byId(USER_WIDGETS, tahoe, "darkMode").compact);
    assert.ok(byId(USER_WIDGETS, tahoe, "nightMode").compact);
    assert.equal(byId(USER_WIDGETS, tahoe, "darkMode").y, byId(USER_WIDGETS, tahoe, "nightMode").y);
    assert.equal(byId(USER_WIDGETS, tahoe, "doNotDisturb").compact, false);
    assert.ok(tahoe.frames.some(f => f.id === "tahoe_connectivity"));
    assert.ok(tahoe.frames.some(f => f.id === "tahoe_display_capsule"));
    assert.ok(tahoe.frames.some(f => f.id === "tahoe_audio_capsule"));

    // Adwaita: battery + action buttons at top, open sliders directly beneath, paired 2-col pills, user footer at bottom.
    assert.equal(byId(USER_WIDGETS, adwaita, "battery").y, 0);
    assert.equal(byId(USER_WIDGETS, adwaita, "settings").y, byId(USER_WIDGETS, adwaita, "lock").y);
    assert.ok(byId(USER_WIDGETS, adwaita, "volumeSlider").y < byId(USER_WIDGETS, adwaita, "wifi").y);
    assert.equal(byId(USER_WIDGETS, adwaita, "wifi").y, byId(USER_WIDGETS, adwaita, "bluetooth").y);
    assert.equal(byId(USER_WIDGETS, adwaita, "wifi").bare, false);
    assert.ok(byId(USER_WIDGETS, adwaita, "user").y > byId(USER_WIDGETS, adwaita, "builtin_vpn").y);

    // Paper: masthead, single-column ruled network ledger, media ledger, 4-up compact toggle stamps, footer rule.
    assert.ok(paper.frames.some(f => f.id === "paper_masthead"));
    assert.ok(paper.frames.some(f => f.id === "paper_network" && f.dividers.length === 2));
    assert.equal(byId(USER_WIDGETS, paper, "wifi").bare, true);
    assert.ok(byId(USER_WIDGETS, paper, "bluetooth").y > byId(USER_WIDGETS, paper, "wifi").y);
    assert.equal(byId(USER_WIDGETS, paper, "darkMode").y, byId(USER_WIDGETS, paper, "idleInhibitor").y);
    assert.ok(byId(USER_WIDGETS, paper, "darkMode").compact);
    assert.ok(byId(USER_WIDGETS, paper, "edit").y > byId(USER_WIDGETS, paper, "battery").y);

    const fingerprints = new Set([tahoe, adwaita, paper].map(l => l.slots.map(s => `${s.x},${s.y},${s.w},${s.h}`).join("|")));
    assert.equal(fingerprints.size, 3);
});

test("handles sparse configs, multiple instances, plugins and unknown widgets", () => {
    const weird = [
        { id: "edit", enabled: true, w: 1, h: 1, small: true },
        { id: "brightnessSlider", instanceId: "b1", enabled: true, w: 6, h: 1 },
        { id: "brightnessSlider", instanceId: "b2", enabled: true, w: 6, h: 1 },
        { id: "plugin_weather", enabled: true, w: 3, h: 1 },
        { id: "diskUsage", instanceId: "d1", enabled: true, w: 3, h: 1 },
        { id: "quickTiles", instanceId: "q1", enabled: true, w: 6, h: 1 }
    ];
    const m = metricsFor(6);
    for (const style of styleLayout.SUPPORTED_STYLES) {
        const layout = styleLayout.buildStyleLayout(style, weird, m);
        assertValidLayout(weird, layout, m.width, `${style}-weird`);
    }
    const onlyEdit = [{ id: "edit", enabled: true, w: 1, h: 1, small: true }];
    for (const style of styleLayout.SUPPORTED_STYLES) {
        const layout = styleLayout.buildStyleLayout(style, onlyEdit, m);
        assertValidLayout(onlyEdit, layout, m.width, `${style}-only-edit`);
    }
});

test("RTL mirroring reflects slots, frames and dividers inside panel width", () => {
    const ltrM = metricsFor(6, { mirror: false });
    const rtlM = metricsFor(6, { mirror: true });
    for (const style of styleLayout.SUPPORTED_STYLES) {
        const ltr = styleLayout.buildStyleLayout(style, USER_WIDGETS, ltrM);
        const rtl = styleLayout.buildStyleLayout(style, USER_WIDGETS, rtlM);
        assertValidLayout(USER_WIDGETS, rtl, rtlM.width, `${style}-rtl`);
        for (let i = 0; i < ltr.slots.length; i++) {
            assert.equal(rtl.slots[i].x, Math.round(ltrM.width - ltr.slots[i].x - ltr.slots[i].w), `${style} slot ${i} x`);
            assert.equal(rtl.slots[i].y, ltr.slots[i].y, `${style} slot ${i} y`);
        }
        for (let i = 0; i < ltr.frames.length; i++) {
            assert.equal(rtl.frames[i].x, Math.round(ltrM.width - ltr.frames[i].x - ltr.frames[i].w), `${style} frame ${i} x`);
        }
    }
});

test("insertBand opens below straddling cards without slicing frames", () => {
    const m = metricsFor(6);
    const tahoe = styleLayout.buildStyleLayout("tahoe", USER_WIDGETS, m);
    const wifiIdx = USER_WIDGETS.findIndex(w => w.id === "wifi");
    const expanded = styleLayout.insertBand(tahoe, wifiIdx, 200);
    const connFrame = tahoe.frames.find(f => f.id === "tahoe_connectivity");
    assert.ok(expanded.bandY >= connFrame.y + connFrame.h, "band sliced inside connectivity card");
    assert.equal(expanded.totalHeight, tahoe.totalHeight + 200);
    const displayFrameBefore = tahoe.frames.find(f => f.id === "tahoe_display_capsule");
    const displayFrameAfter = expanded.frames.find(f => f.id === "tahoe_display_capsule");
    assert.equal(displayFrameAfter.y, displayFrameBefore.y + 200);
    assert.equal(displayFrameAfter.labelY, displayFrameBefore.labelY + 200);
    const connFrameAfter = expanded.frames.find(f => f.id === "tahoe_connectivity");
    assert.equal(connFrameAfter.y, connFrame.y);
});

test("unknown style returns null so caller falls back to saved grid", () => {
    assert.equal(styleLayout.isSupportedStyle("classic"), false);
    assert.equal(styleLayout.buildStyleLayout("classic", USER_WIDGETS, metricsFor(6)), null);
});

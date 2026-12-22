import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import vm from "node:vm";
import { loadScript } from "./qml-script.mjs";

const Spec = loadScript(new URL("../Common/settings/SettingsSpec.js", import.meta.url));
const store = loadScript(new URL("../Common/settings/SettingsStore.js", import.meta.url));

function settingsRuntime(initial = {}) {
    const source = readFileSync(new URL("../Common/SettingsData.qml", import.meta.url), "utf8");
    const warnings = [];
    const context = vm.createContext(Object.assign({
        Spec,
        Store: store,
        AdminPolicy: { lockSettings: {} },
        DensityPresets: { LEVELS: ["spacious", "comfortable", "compact", "dense"] },
        Shape: { normalizeStrength: v => v },
        log: { warn: (...args) => warnings.push(args.join(" ")) },
        _syncingDesignStyle: false,
        designStyleMode: "material",
        macTahoeUiEnabled: false,
        paperModeEnabled: false,
        saveSettings() {},
        clearIslandBars() {},
        _hooks: {},
        warnings
    }, initial));
    context.root = context;
    for (const name of ["applyDesignStyle", "_syncDesignStyleFromLegacyFlags", "setDesignStyle", "set", "isManaged"]) {
        const match = source.match(new RegExp(`^    function ${name}\\(([^)]*)\\) \\{\\n[\\s\\S]*?^    \\}`, "m"));
        assert.ok(match, `missing function ${name}`);
        vm.runInContext(match[0], context);
    }
    context._hooks.applyDesignStyle = context.applyDesignStyle;
    return context;
}

test("legacy configs without designStyleMode derive the active style with paper precedence", () => {
    const cases = [
        [{}, "material", false, false],
        [{ macTahoeUiEnabled: true }, "tahoe", true, false],
        [{ paperModeEnabled: true }, "paper", false, true],
        [{ macTahoeUiEnabled: true, paperModeEnabled: true }, "paper", false, true],
        [{ designStyleMode: " AdWaItA ", paperModeEnabled: true }, "adwaita", false, false],
        [{ designStyleMode: "invalid", macTahoeUiEnabled: true }, "tahoe", true, false]
    ];
    for (const [json, style, tahoe, paper] of cases) {
        const root = { settingsConfigVersion: 999 };
        store.parse(root, Object.assign({ configVersion: 999 }, json));
        assert.equal(root.designStyleMode, style);
        assert.equal(root.macTahoeUiEnabled, tahoe);
        assert.equal(root.paperModeEnabled, paper);
    }
});

test("explicit designStyleMode normalizes legacy flags on load and persists alongside them", () => {
    const root = { settingsConfigVersion: 999 };
    store.parse(root, { configVersion: 999, designStyleMode: "adwaita", macTahoeUiEnabled: true, paperModeEnabled: true });
    assert.equal(root.designStyleMode, "adwaita");
    assert.equal(root.macTahoeUiEnabled, false);
    assert.equal(root.paperModeEnabled, false);

    const outAdwaita = store.toJson(root, new Set());
    assert.equal(outAdwaita.designStyleMode, "adwaita");
    assert.equal("macTahoeUiEnabled" in outAdwaita, false);
    assert.equal("paperModeEnabled" in outAdwaita, false);

    root.designStyleMode = "tahoe";
    root.macTahoeUiEnabled = true;
    const outTahoe = store.toJson(root, new Set());
    assert.equal(outTahoe.designStyleMode, "tahoe");
    assert.equal(outTahoe.macTahoeUiEnabled, true);

    root.designStyleMode = "paper";
    root.macTahoeUiEnabled = false;
    root.paperModeEnabled = true;
    const outPaper = store.toJson(root, new Set());
    assert.equal(outPaper.designStyleMode, "paper");
    assert.equal(outPaper.paperModeEnabled, true);
    assert.equal("macTahoeUiEnabled" in outPaper, false);
});

test("setDesignStyle synchronizes legacy flags and rejects unknown modes", () => {
    const rt = settingsRuntime();
    assert.equal(rt.setDesignStyle("tahoe"), true);
    assert.equal(rt.designStyleMode, "tahoe");
    assert.equal(rt.macTahoeUiEnabled, true);
    assert.equal(rt.paperModeEnabled, false);

    assert.equal(rt.setDesignStyle("paper"), true);
    assert.equal(rt.designStyleMode, "paper");
    assert.equal(rt.macTahoeUiEnabled, false);
    assert.equal(rt.paperModeEnabled, true);

    assert.equal(rt.setDesignStyle("adwaita"), true);
    assert.equal(rt.designStyleMode, "adwaita");
    assert.equal(rt.macTahoeUiEnabled, false);
    assert.equal(rt.paperModeEnabled, false);

    assert.equal(rt.setDesignStyle("nope"), false);
    assert.equal(rt.designStyleMode, "adwaita");
    assert.equal(rt.warnings.length, 1);
});

test("legacy flag updates keep designStyleMode in sync without clobbering adwaita", () => {
    const rt = settingsRuntime({ designStyleMode: "adwaita" });
    rt.macTahoeUiEnabled = false;
    rt._syncDesignStyleFromLegacyFlags();
    assert.equal(rt.designStyleMode, "adwaita");

    rt.macTahoeUiEnabled = true;
    rt._syncDesignStyleFromLegacyFlags();
    assert.equal(rt.designStyleMode, "tahoe");

    rt.paperModeEnabled = true;
    rt._syncDesignStyleFromLegacyFlags();
    assert.equal(rt.designStyleMode, "paper");

    rt.paperModeEnabled = false;
    rt.macTahoeUiEnabled = false;
    rt._syncDesignStyleFromLegacyFlags();
    assert.equal(rt.designStyleMode, "material");
});

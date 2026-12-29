import assert from "node:assert/strict";
import test from "node:test";
import { loadScript } from "./qml-script.mjs";

const store = loadScript(new URL("../Common/settings/SettingsStore.js", import.meta.url));
const { SPEC } = loadScript(new URL("../Common/settings/SettingsSpec.js", import.meta.url));

test("saved values follow a renamed key, and a value under the new name wins", () => {
    const settings = { labwcMinimizeStyle: "macos", labwcSessionRestoreEnabled: false, labwcMinimizeDuration: 320, windowMinimizeDuration: 150 };
    store.renameKeys(settings);
    assert.deepEqual(settings, { windowMinimizeStyle: "macos", sessionRestoreEnabled: false, windowMinimizeDuration: 150 });
});

test("every renamed key exists", () => {
    for (const key of Object.values(store.RENAMED_KEYS))
        assert.ok(SPEC[key], key);
});

import assert from "node:assert/strict";
import test from "node:test";
import { loadScript } from "./qml-script.mjs";

const ini = loadScript(new URL("../Services/Compositor/IniFile.js", import.meta.url));

test("an empty file gets the section and its keys", () => {
    assert.equal(ini.setValues("", "general", { enabled: true, delay: 3 }), "[general]\nenabled=true\ndelay=3\n");
});

test("only the named keys of the named section change", () => {
    const before = "# mine\n[other]\nenabled=false\n\n[general]\n# enabled=maybe\nenabled = false\nexclude=foot;kitty\n\n[last]\ndelay=9\n";
    const after = "# mine\n[other]\nenabled=false\n\n[general]\n# enabled=maybe\nenabled=true\nexclude=foot;kitty\ndelay=0\n\n[last]\ndelay=9\n";
    assert.equal(ini.setValues(before, "general", { enabled: true, delay: 0 }), after);
    assert.equal(ini.setValues(after, "general", { enabled: true, delay: 0 }), after);
});

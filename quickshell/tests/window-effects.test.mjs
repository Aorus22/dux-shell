import assert from "node:assert/strict";
import test from "node:test";
import { loadScript } from "./qml-script.mjs";

const effects = loadScript(new URL("../Services/Compositor/WindowEffects.js", import.meta.url));
const args = (name, settings, lightMode = false) => Object.fromEntries(effects.args(name, settings, lightMode).map(arg => {
    const split = arg.indexOf("=");
    return [arg.slice(0, split), arg.slice(split + 1)];
}));

test("hand-edited settings cannot push values outside the slider ranges", () => {
    const blur = args("blur", { glassIOR: 9, glassThickness: -3, glassNoise: 0.0123456, glassTint: "AABBCC", glassInnerShadowColor: "#80aabbcc", glassBlurSource: "bogus" });
    assert.equal(blur.ior, "4");
    assert.equal(blur.thickness, "0");
    assert.equal(blur.noise, "0.012");
    assert.equal(blur.tint, "#aabbcc");
    assert.equal(blur.innerShadowColor, "#ffffff");
    assert.equal(blur.source, "backdrop");
});

test("turning blur off also turns off GTK blur, in the format gtk-blur.conf expects", () => {
    const off = args("blur", { blurEnabled: false, glassGtkBlurEnabled: true, glassGtkOpaqueWhenMaximized: true });
    assert.deepEqual([off.strength, off.gtkEnabled, off.gtkOpaqueWhenMaximized], ["0", "false", "true"]);
    assert.equal(args("blur", { blurEnabled: true, glassGtkBlurEnabled: true }).gtkEnabled, "true");
});

test("adaptive darkening applies only in dark mode and when enabled", () => {
    assert.equal(args("blur", { glassAdaptiveDarken: 0.6 }).adaptiveDarken, "0.6");
    assert.equal(args("blur", { glassAdaptiveDarken: 0.6 }, true).adaptiveDarken, "0");
    assert.equal(args("blur", { glassAdaptiveDarken: 0.6, glassAdaptiveDarkenEnabled: false }).adaptiveDarken, "0");
});

test("the paper shader stays off while paper mode is off", () => {
    assert.equal(args("paper", { paperModeEnabled: false, paperCompositorShader: true }).shader, "no");
    assert.equal(args("paper", { paperModeEnabled: true, paperCompositorShader: true }).shader, "yes");
});

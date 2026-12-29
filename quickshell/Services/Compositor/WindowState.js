.pragma library

const SHELL_APP_IDS = ["org.quickshell", "dev.duxlabs.shell", "com.danklinux.dms"];

function _validWindow(source) {
    return source && typeof source === "object"
        && typeof source.id === "string" && /^[0-9]+$/.test(source.id)
        && typeof source.title === "string"
        && typeof source.appId === "string"
        && typeof source.output === "string"
        && Number.isInteger(source.x) && Number.isInteger(source.y)
        && Number.isInteger(source.width) && source.width >= 0
        && Number.isInteger(source.height) && source.height >= 0
        && typeof source.minimized === "boolean"
        && typeof source.omnipresent === "boolean";
}

function _validWorkspace(source) {
    return source && typeof source === "object"
        && Number.isInteger(source.index) && source.index > 0
        && typeof source.name === "string"
        && typeof source.active === "boolean"
        && Array.isArray(source.windows);
}

function validate(snapshot) {
    if (!snapshot || typeof snapshot !== "object" || snapshot.error
            || typeof snapshot.focusedOutput !== "string"
            || !Array.isArray(snapshot.workspaces) || snapshot.workspaces.length < 1)
        return null;

    const indexes = Object.create(null);
    const omnipresentById = Object.create(null);
    const workspaces = [];
    let activeCount = 0;

    for (const workspace of snapshot.workspaces) {
        if (!_validWorkspace(workspace) || indexes[workspace.index])
            return null;
        indexes[workspace.index] = true;
        if (workspace.active)
            activeCount++;

        const seen = Object.create(null);
        const windows = [];
        for (const window of workspace.windows) {
            if (!_validWindow(window) || seen[window.id])
                return null;
            seen[window.id] = true;
            // Only a window shown on every workspace may be listed more than once
            const previous = omnipresentById[window.id];
            if (previous !== undefined && (!previous || !window.omnipresent))
                return null;
            omnipresentById[window.id] = window.omnipresent;
            windows.push({
                id: window.id,
                identifier: typeof window.identifier === "string" ? window.identifier : "",
                title: window.title,
                appId: window.appId,
                output: window.output,
                x: window.x,
                y: window.y,
                width: window.width,
                height: window.height,
                focused: window.focused === true,
                minimized: window.minimized,
                omnipresent: window.omnipresent
            });
        }
        workspaces.push({
            index: workspace.index,
            name: workspace.name,
            active: workspace.active,
            windows: windows
        });
    }
    return activeCount === 1 ? { focusedOutput: snapshot.focusedOutput, workspaces: workspaces } : null;
}

function parse(text) {
    try {
        return validate(JSON.parse(String(text).trim()));
    } catch (error) {
        return null;
    }
}

function activeWindows(state) {
    const active = state?.workspaces.find(workspace => workspace.active);
    return (active?.windows ?? []).filter(window => window.appId !== "");
}

// Changes only when filterToplevels() could answer differently. Sorted because the
// compositor lists the focused window first.
function filterSignature(state) {
    return JSON.stringify(activeWindows(state).map(window => [window.id, window.appId, window.title, window.output].join("\n")).sort());
}

function _onScreen(toplevel, screenName) {
    const screens = toplevel.screens;
    return screenName === "" || !screens || screens.length === 0
        || screens.some(screen => screen && screen.name === screenName);
}

// The toplevel protocol carries no workspace, so windows are paired by app id and title.
// A window without an output yet (just mapped) passes on every screen.
function filterToplevels(toplevels, state, screenName) {
    const wanted = String(screenName ?? "");
    const slots = Object.create(null);
    for (const window of activeWindows(state)) {
        if (wanted !== "" && window.output !== "" && window.output !== wanted)
            continue;
        (slots[window.appId] = slots[window.appId] || []).push(window.title);
    }

    const shown = new Array(toplevels.length).fill(false);
    // Exact titles first, so a same-app window from another workspace cannot take the slot
    for (let i = 0; i < toplevels.length; i++) {
        const toplevel = toplevels[i];
        if (!toplevel)
            continue;
        if (SHELL_APP_IDS.includes(toplevel.appId)) {
            shown[i] = _onScreen(toplevel, wanted);
            continue;
        }
        const titles = slots[String(toplevel.appId ?? "")];
        const match = titles ? titles.indexOf(String(toplevel.title ?? "")) : -1;
        if (match >= 0) {
            titles.splice(match, 1);
            shown[i] = true;
        }
    }
    for (let i = 0; i < toplevels.length; i++) {
        const toplevel = toplevels[i];
        if (!toplevel || shown[i] || SHELL_APP_IDS.includes(toplevel.appId))
            continue;
        const titles = slots[String(toplevel.appId ?? "")];
        if (titles && titles.length > 0) {
            titles.pop();
            shown[i] = true;
        }
    }

    const result = [];
    for (let i = 0; i < toplevels.length; i++) {
        if (shown[i])
            result.push(toplevels[i]);
    }
    return result;
}

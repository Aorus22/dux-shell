// Material uses the native editable grid, including the saved widget order and sizes.
var SUPPORTED_STYLES = ["tahoe", "adwaita", "paper"];

var CONNECTIVITY_IDS = ["wifi", "bluetooth", "builtin_vpn", "builtin_tailscale"];
var AUDIO_DEVICE_IDS = ["audioOutput", "audioInput"];
var SLIDER_IDS = ["brightnessSlider", "volumeSlider", "inputVolumeSlider"];
var TOGGLE_IDS = ["darkMode", "nightMode", "doNotDisturb", "idleInhibitor"];
var ACTION_IDS = ["edit", "lock", "power", "settings"];
var FULL_WIDTH_EXTRA_IDS = ["runningApps", "quickTiles"];

function isSupportedStyle(style) {
    return typeof style === "string" && SUPPORTED_STYLES.indexOf(style) >= 0;
}

function isSliderId(id) {
    return SLIDER_IDS.indexOf(id) >= 0;
}

function isActionId(id) {
    return ACTION_IDS.indexOf(id) >= 0;
}

function isConnectivityId(id) {
    return CONNECTIVITY_IDS.indexOf(id) >= 0;
}

function isAudioDeviceId(id) {
    return AUDIO_DEVICE_IDS.indexOf(id) >= 0;
}

function isToggleId(id) {
    return TOGGLE_IDS.indexOf(id) >= 0;
}

function orderByIds(entries, preferredIds) {
    return entries.slice().sort((a, b) => {
        const ai = preferredIds.indexOf(a.item.id);
        const bi = preferredIds.indexOf(b.item.id);
        const ao = ai < 0 ? preferredIds.length : ai;
        const bo = bi < 0 ? preferredIds.length : bi;
        return ao - bo || a.index - b.index;
    });
}

function categorize(items) {
    const groups = {
        user: null,
        actions: [],
        connectivity: [],
        audioDevices: [],
        sliders: [],
        toggles: [],
        battery: null,
        extras: []
    };
    for (let i = 0; i < items.length; i++) {
        const item = items[i];
        if (!item)
            continue;
        const id = item.id || "";
        const entry = {
            index: i,
            item: item
        };
        if (id === "user" && !groups.user)
            groups.user = entry;
        else if (isActionId(id))
            groups.actions.push(entry);
        else if (isConnectivityId(id))
            groups.connectivity.push(entry);
        else if (isAudioDeviceId(id))
            groups.audioDevices.push(entry);
        else if (isSliderId(id))
            groups.sliders.push(entry);
        else if (isToggleId(id))
            groups.toggles.push(entry);
        else if (id === "battery" && !groups.battery)
            groups.battery = entry;
        else
            groups.extras.push(entry);
    }
    groups.connectivity = orderByIds(groups.connectivity, CONNECTIVITY_IDS);
    groups.audioDevices = orderByIds(groups.audioDevices, AUDIO_DEVICE_IDS);
    groups.sliders = orderByIds(groups.sliders, SLIDER_IDS);
    groups.toggles = orderByIds(groups.toggles, TOGGLE_IDS);
    return groups;
}

function normalizeMetrics(metrics) {
    const m = metrics || {};
    const columns = Math.max(1, Number(m.columns) || 6);
    const gap = Math.max(0, Number.isFinite(m.gap) ? m.gap : 8);
    const width = Math.max(1, Number.isFinite(m.width) ? m.width : columns * 56 + (columns - 1) * gap);
    const tileHeight = Math.max(36, Number.isFinite(m.tileHeight) ? m.tileHeight : 56);
    const smallRowHeight = Math.max(28, Number.isFinite(m.smallRowHeight) ? m.smallRowHeight : 40);
    const iconBoxSize = Math.max(28, Number.isFinite(m.iconBoxSize) ? m.iconBoxSize : 40);
    const cardPadding = Math.max(6, Number.isFinite(m.cardPadding) ? m.cardPadding : gap);
    const innerGap = Math.max(4, Math.round(gap * 0.65));
    const sectionHeaderHeight = Math.max(18, Number.isFinite(m.sectionHeaderHeight) ? m.sectionHeaderHeight : Math.round(smallRowHeight * 0.5));
    const cardRadius = Math.max(0, Number.isFinite(m.cardRadius) ? m.cardRadius : 16);
    const colW = (width - gap * (columns - 1)) / columns;
    const labels = m.labels || {};
    return {
        columns: columns,
        gap: gap,
        innerGap: innerGap,
        width: width,
        tileHeight: tileHeight,
        smallRowHeight: smallRowHeight,
        iconBoxSize: iconBoxSize,
        cardPadding: cardPadding,
        sectionHeaderHeight: sectionHeaderHeight,
        cardRadius: cardRadius,
        colW: colW,
        mirror: m.mirror === true,
        labels: {
            network: labels.network || "Network",
            audio: labels.audio || "Audio",
            display: labels.display || "Display",
            system: labels.system || "System",
            devices: labels.devices || "Devices"
        }
    };
}

function makeSlot(x, y, w, h, m, flags) {
    const pitchX = Math.max(1, m.colW + m.gap);
    const pitchY = Math.max(1, m.tileHeight + m.gap);
    const cols = Math.max(0.5, Math.round(((w + m.gap) / pitchX) * 2) / 2);
    const rows = Math.max(0.5, Math.round(((h + m.gap) / pitchY) * 2) / 2);
    const col = Math.max(0, Math.round((x / pitchX) * 2) / 2);
    const row = Math.max(0, Math.round((y / pitchY) * 2) / 2);
    return {
        x: Math.round(x),
        y: Math.round(y),
        w: Math.max(1, Math.round(w)),
        h: Math.max(1, Math.round(h)),
        col: col,
        row: row,
        cols: cols,
        rows: rows,
        small: !!(flags && flags.small),
        compact: !!(flags && flags.compact),
        bare: !!(flags && flags.bare)
    };
}

function makeFrame(id, kind, x, y, w, h, radius, opts) {
    const o = opts || {};
    return {
        id: id,
        kind: kind,
        x: Math.round(x),
        y: Math.round(y),
        w: Math.max(0, Math.round(w)),
        h: Math.max(0, Math.round(h)),
        radius: Math.max(0, Math.round(radius)),
        label: o.label || "",
        labelY: Math.round(Number.isFinite(o.labelY) ? o.labelY : y),
        labelHeight: Math.round(Number.isFinite(o.labelHeight) ? o.labelHeight : 0),
        dividers: o.dividers || [],
        seed: Number.isFinite(o.seed) ? o.seed : 1
    };
}

function hDivider(x, y, w) {
    return {
        orientation: "h",
        x: Math.round(x),
        y: Math.round(y),
        w: Math.max(0, Math.round(w)),
        h: 1
    };
}

function vDivider(x, y, h) {
    return {
        orientation: "v",
        x: Math.round(x),
        y: Math.round(y),
        w: 1,
        h: Math.max(0, Math.round(h))
    };
}

function placePairGrid(slots, entries, x, y, w, rowH, gap, m, flags) {
    if (entries.length === 0)
        return y;
    const halfW = (w - gap) / 2;
    let curY = y;
    let pending = [];
    const flushPending = () => {
        for (let i = 0; i < pending.length; i += 2) {
            const left = pending[i];
            const right = pending[i + 1];
            if (!right) {
                slots[left.index] = makeSlot(x, curY, w, rowH, m, flags);
            } else {
                slots[left.index] = makeSlot(x, curY, halfW, rowH, m, flags);
                slots[right.index] = makeSlot(x + halfW + gap, curY, w - halfW - gap, rowH, m, flags);
            }
            curY += rowH + gap;
        }
        pending = [];
    };
    for (let i = 0; i < entries.length; i++) {
        const entry = entries[i];
        if (FULL_WIDTH_EXTRA_IDS.indexOf(entry.item.id) >= 0) {
            flushPending();
            const fullH = entry.item.id === "runningApps" ? Math.max(m.smallRowHeight, rowH - 8) : rowH;
            slots[entry.index] = makeSlot(x, curY, w, fullH, m, {
                small: entry.item.id === "runningApps",
                compact: false,
                bare: false
            });
            curY += fullH + gap;
        } else {
            pending.push(entry);
        }
    }
    flushPending();
    return curY - gap;
}

function placeStackedRows(slots, entries, x, y, w, rowH, gap, m, flags, withDividers) {
    const dividers = [];
    let curY = y;
    for (let i = 0; i < entries.length; i++) {
        const entry = entries[i];
        const isSlider = isSliderId(entry.item.id);
        const h = typeof rowH === "function" ? rowH(entry, i) : rowH;
        const itemFlags = typeof flags === "function" ? flags(entry, i) : Object.assign({
            small: isSlider,
            compact: false,
            bare: !isSlider
        }, flags);
        slots[entry.index] = makeSlot(x, curY, w, h, m, itemFlags);
        if (withDividers && i < entries.length - 1)
            dividers.push(hDivider(x, curY + h + gap / 2, w));
        curY += h + gap;
    }
    return {
        bottom: entries.length > 0 ? curY - gap : y,
        dividers: dividers
    };
}

function placeActionButtons(slots, ordered, x, y, btnSize, gap, m, bare) {
    let curX = x;
    for (let i = 0; i < ordered.length; i++) {
        slots[ordered[i].index] = makeSlot(curX, y, btnSize, btnSize, m, {
            small: true,
            compact: true,
            bare: !!bare
        });
        curX += btnSize + gap;
    }
    return curX - gap;
}

function buildTahoeLayout(items, g, m) {
    const slots = new Array(items.length);
    const frames = [];
    const pad = m.cardPadding;
    const gGap = m.innerGap;
    const sectionGap = Math.max(m.gap, Math.round(m.gap * 1.15));
    let y = 0;

    // Header: user profile on left + compact glass capsule of actions on right.
    const actions = orderByIds(g.actions, ["lock", "power", "settings", "edit"]);
    const capPad = Math.max(4, Math.round(gGap * 0.8));
    const btnGap = Math.max(4, Math.round(gGap * 0.7));
    const btnSize = Math.min(m.iconBoxSize, Math.max(30, Math.round(m.smallRowHeight * 0.92)));
    const capW = actions.length > 0 ? actions.length * btnSize + (actions.length - 1) * btnGap + capPad * 2 : 0;
    const capH = btnSize + capPad * 2;
    const userH = Math.max(capH, Math.round(m.tileHeight * 0.88));
    const canShareHeader = g.user && actions.length > 0 && (m.width - capW - m.gap) >= Math.max(120, userH * 2);

    if (canShareHeader) {
        slots[g.user.index] = makeSlot(0, y, m.width - capW - m.gap, userH, m, {
            small: false,
            compact: false,
            bare: false
        });
        const capX = m.width - capW;
        const capY = y + (userH - capH) / 2;
        frames.push(makeFrame("tahoe_header_actions", "capsuleStrip", capX, capY, capW, capH, capH / 2));
        placeActionButtons(slots, actions, capX + capPad, capY + capPad, btnSize, btnGap, m, true);
        y += userH + sectionGap;
    } else {
        if (g.user) {
            slots[g.user.index] = makeSlot(0, y, m.width, userH, m, {
                small: false,
                compact: false,
                bare: false
            });
            y += userH + m.gap;
        }
        if (actions.length > 0) {
            const capX = Math.max(0, m.width - capW);
            frames.push(makeFrame("tahoe_header_actions", "capsuleStrip", capX, y, Math.min(capW, m.width), capH, capH / 2));
            placeActionButtons(slots, actions, capX + capPad, y + capPad, btnSize, btnGap, m, true);
            y += capH + sectionGap;
        }
    }

    // Hero bento zone: grouped connectivity card (left) + mixed-size modules (right).
    const conn = g.connectivity;
    const toggles = g.toggles;
    const hasLeft = conn.length > 0;
    const hasRight = toggles.length > 0;
    if (hasLeft || hasRight) {
        const split = hasLeft && hasRight && m.width >= 250;
        const leftW = split ? Math.round((m.width - m.gap) * 0.49) : m.width;
        const rightX = split ? leftW + m.gap : 0;
        const rightW = split ? m.width - rightX : m.width;

        const connRowH = Math.max(m.iconBoxSize + 6, Math.round(m.tileHeight * 0.88));
        const leftMinH = hasLeft ? pad * 2 + conn.length * connRowH + Math.max(0, conn.length - 1) * gGap : 0;

        // Right column packs 2 compact square toggles on row 0 when >= 3 exist, then wide pills below.
        const pairTop = toggles.length >= 3 && rightW >= 110;
        const rightRowCount = pairTop ? 1 + (toggles.length - 2) : toggles.length;
        const rightMinRowH = Math.max(m.iconBoxSize + 8, Math.round(m.tileHeight * 0.88));
        const rightMinH = hasRight ? rightRowCount * rightMinRowH + Math.max(0, rightRowCount - 1) * m.gap : 0;

        const heroH = split ? Math.max(leftMinH, rightMinH) : (hasLeft ? leftMinH : rightMinH);

        if (hasLeft) {
            const stretchRowH = (heroH - pad * 2 - Math.max(0, conn.length - 1) * gGap) / conn.length;
            const placed = placeStackedRows(slots, conn, pad, y + pad, leftW - pad * 2, stretchRowH, gGap, m, {
                small: false,
                compact: false,
                bare: true
            }, true);
            frames.push(makeFrame("tahoe_connectivity", "groupCard", 0, y, leftW, heroH, m.cardRadius, {
                dividers: placed.dividers,
                seed: 11
            }));
        }

        const rY = split ? y : (hasLeft ? y + leftMinH + sectionGap : y);
        if (hasRight) {
            const rTotalH = split ? heroH : rightMinH;
            const rRowH = (rTotalH - Math.max(0, rightRowCount - 1) * m.gap) / rightRowCount;
            let curY = rY;
            let idx = 0;
            if (pairTop) {
                const sqW = (rightW - m.gap) / 2;
                slots[toggles[0].index] = makeSlot(rightX, curY, sqW, rRowH, m, {
                    small: false,
                    compact: true,
                    bare: false
                });
                slots[toggles[1].index] = makeSlot(rightX + sqW + m.gap, curY, rightW - sqW - m.gap, rRowH, m, {
                    small: false,
                    compact: true,
                    bare: false
                });
                curY += rRowH + m.gap;
                idx = 2;
            }
            for (; idx < toggles.length; idx++) {
                slots[toggles[idx].index] = makeSlot(rightX, curY, rightW, rRowH, m, {
                    small: false,
                    compact: false,
                    bare: false
                });
                curY += rRowH + m.gap;
            }
        }
        y = split ? y + heroH + sectionGap : (hasRight ? rY + rightMinH + sectionGap : y + leftMinH + sectionGap);
    }

    // Labeled Display & Audio capsule cards for sliders.
    const displaySliders = g.sliders.filter(s => s.item.id === "brightnessSlider");
    const audioSliders = g.sliders.filter(s => s.item.id !== "brightnessSlider");
    const sliderGroups = [];
    if (displaySliders.length > 0)
        sliderGroups.push({
            id: "tahoe_display_capsule",
            label: m.labels.display,
            entries: displaySliders,
            seed: 21
        });
    if (audioSliders.length > 0)
        sliderGroups.push({
            id: "tahoe_audio_capsule",
            label: m.labels.audio,
            entries: audioSliders,
            seed: 29
        });
    for (let i = 0; i < sliderGroups.length; i++) {
        const sg = sliderGroups[i];
        const innerY = y + pad + m.sectionHeaderHeight;
        const placed = placeStackedRows(slots, sg.entries, pad, innerY, m.width - pad * 2, m.smallRowHeight, gGap, m, {
            small: true,
            compact: false,
            bare: false
        }, true);
        const cardH = (placed.bottom + pad) - y;
        frames.push(makeFrame(sg.id, "capsuleCard", 0, y, m.width, cardH, m.cardRadius, {
            label: sg.label,
            labelY: y + Math.max(4, Math.round(pad * 0.7)),
            labelHeight: m.sectionHeaderHeight,
            dividers: placed.dividers,
            seed: sg.seed
        }));
        y += cardH + m.gap;
    }

    // Paired audio devices inside a shared horizontal glass card.
    if (g.audioDevices.length > 0) {
        const devH = Math.max(m.iconBoxSize + 8, Math.round(m.tileHeight * 0.88));
        const cardH = devH + pad * 2;
        if (g.audioDevices.length >= 2 && m.width >= 260) {
            const devW = (m.width - pad * 2 - gGap * 2) / 2;
            slots[g.audioDevices[0].index] = makeSlot(pad, y + pad, devW, devH, m, {
                small: false,
                compact: false,
                bare: true
            });
            const rightX = pad + devW + gGap * 2;
            slots[g.audioDevices[1].index] = makeSlot(rightX, y + pad, m.width - pad - rightX, devH, m, {
                small: false,
                compact: false,
                bare: true
            });
            frames.push(makeFrame("tahoe_audio_devices", "groupCard", 0, y, m.width, cardH, m.cardRadius, {
                dividers: [vDivider(pad + devW + gGap, y + pad, devH)],
                seed: 37
            }));
            y += cardH + m.gap;
            if (g.audioDevices.length > 2) {
                const rest = g.audioDevices.slice(2);
                y = placePairGrid(slots, rest, 0, y, m.width, devH, m.gap, m, {
                    small: false,
                    compact: false,
                    bare: false
                }) + m.gap;
            }
        } else {
            const placed = placeStackedRows(slots, g.audioDevices, pad, y + pad, m.width - pad * 2, devH, gGap, m, {
                small: false,
                compact: false,
                bare: true
            }, true);
            const h = (placed.bottom + pad) - y;
            frames.push(makeFrame("tahoe_audio_devices", "groupCard", 0, y, m.width, h, m.cardRadius, {
                dividers: placed.dividers,
                seed: 37
            }));
            y += h + m.gap;
        }
    }

    // Remaining utility modules (battery + extras).
    const utilities = (g.battery ? [g.battery] : []).concat(g.extras);
    if (utilities.length > 0) {
        const utilH = Math.max(m.iconBoxSize + 8, Math.round(m.tileHeight * 0.9));
        y = placePairGrid(slots, utilities, 0, y, m.width, utilH, m.gap, m, {
            small: false,
            compact: false,
            bare: false
        }) + m.gap;
    }

    return {
        slots: slots,
        frames: frames,
        totalHeight: Math.max(0, y > 0 ? y - m.gap : 0)
    };
}

function buildAdwaitaLayout(items, g, m) {
    const slots = new Array(items.length);
    const frames = [];
    let y = 0;

    // Row 0: GNOME quick settings action strip (battery pill left, individual circular buttons right).
    const actions = orderByIds(g.actions, ["settings", "edit", "lock", "power"]);
    const btnSize = Math.min(m.iconBoxSize, Math.max(32, Math.round(m.smallRowHeight)));
    const btnGap = Math.max(6, Math.round(m.gap * 0.9));
    const actionsW = actions.length > 0 ? actions.length * btnSize + (actions.length - 1) * btnGap : 0;
    const stripH = Math.max(btnSize, Math.round(m.tileHeight * 0.86));

    if (g.battery && actions.length > 0 && m.width - actionsW - m.gap >= 120) {
        slots[g.battery.index] = makeSlot(0, y, Math.min(m.width - actionsW - m.gap, Math.round(m.width * 0.5)), stripH, m, {
            small: false,
            compact: false,
            bare: false
        });
        placeActionButtons(slots, actions, m.width - actionsW, y + (stripH - btnSize) / 2, btnSize, btnGap, m, false);
        y += stripH + Math.round(m.gap * 1.4);
    } else if (actions.length > 0) {
        placeActionButtons(slots, actions, m.width - actionsW, y, btnSize, btnGap, m, false);
        y += stripH + Math.round(m.gap * 1.25);
        if (g.battery) {
            slots[g.battery.index] = makeSlot(0, y, m.width, m.tileHeight, m, {
                small: false,
                compact: false,
                bare: false
            });
            y += m.tileHeight + m.gap;
        }
    } else if (g.battery) {
        slots[g.battery.index] = makeSlot(0, y, m.width, m.tileHeight, m, {
            small: false,
            compact: false,
            bare: false
        });
        y += m.tileHeight + m.gap;
    }

    // Open full-width sliders immediately under the action strip (no outer card).
    if (g.sliders.length > 0) {
        const orderedSliders = orderByIds(g.sliders, ["volumeSlider", "brightnessSlider", "inputVolumeSlider"]);
        const placed = placeStackedRows(slots, orderedSliders, 0, y, m.width, m.smallRowHeight, m.gap, m, {
            small: true,
            compact: false,
            bare: false
        }, false);
        y = placed.bottom + Math.round(m.gap * 1.5);
    }

    // Uniform paired 2-column pill toggle rows.
    const pairs = g.connectivity.concat(g.audioDevices, g.toggles, g.extras);
    if (pairs.length > 0) {
        const pillH = Math.max(m.iconBoxSize + 8, Math.round(m.tileHeight * 0.94));
        y = placePairGrid(slots, pairs, 0, y, m.width, pillH, m.gap, m, {
            small: false,
            compact: false,
            bare: false
        }) + m.gap;
    }

    // Quiet user identity footer separated by a hairline rule.
    if (g.user) {
        if (y > 0) {
            const ruleY = y + Math.round(m.gap * 0.25);
            frames.push(makeFrame("adwaita_footer_rule", "rule", 0, ruleY, m.width, 1, 0, {
                dividers: [hDivider(0, ruleY, m.width)]
            }));
            y += m.gap;
        }
        const userH = Math.max(m.iconBoxSize + 6, Math.round(m.tileHeight * 0.88));
        slots[g.user.index] = makeSlot(0, y, m.width, userH, m, {
            small: false,
            compact: false,
            bare: false
        });
        y += userH + m.gap;
    }

    return {
        slots: slots,
        frames: frames,
        totalHeight: Math.max(0, y > 0 ? y - m.gap : 0)
    };
}

function buildPaperLayout(items, g, m) {
    const slots = new Array(items.length);
    const frames = [];
    const pad = m.cardPadding;
    const gGap = m.innerGap;
    const sectionGap = m.gap;
    let y = 0;

    // Notebook masthead with ruled ink bottom border.
    if (g.user) {
        const userH = Math.round(m.tileHeight * 0.86);
        const headH = userH + pad;
        slots[g.user.index] = makeSlot(pad, y + Math.round(pad * 0.4), m.width - pad * 2, userH, m, {
            small: false,
            compact: false,
            bare: false
        });
        frames.push(makeFrame("paper_masthead", "notebookHeader", 0, y, m.width, headH, m.cardRadius, {
            dividers: [hDivider(0, y + headH, m.width)],
            seed: 5
        }));
        y += headH + sectionGap;
    }

    // Network ruled ledger (single-column full-width rows with ink hairlines).
    if (g.connectivity.length > 0) {
        const rowH = Math.max(m.iconBoxSize + 4, Math.round(m.tileHeight * 0.8));
        const innerY = y + pad + m.sectionHeaderHeight;
        const placed = placeStackedRows(slots, g.connectivity, pad, innerY, m.width - pad * 2, rowH, gGap, m, {
            small: false,
            compact: false,
            bare: true
        }, true);
        const cardH = (placed.bottom + pad) - y;
        frames.push(makeFrame("paper_network", "notebookSection", 0, y, m.width, cardH, m.cardRadius, {
            label: m.labels.network,
            labelY: y + Math.max(4, Math.round(pad * 0.65)),
            labelHeight: m.sectionHeaderHeight,
            dividers: placed.dividers,
            seed: 13
        }));
        y += cardH + sectionGap;
    }

    // Display & Audio ruled ledger (sliders + audio device rows in one notebook card).
    const mediaEntries = g.sliders.concat(g.audioDevices);
    if (mediaEntries.length > 0) {
        const sectionLabel = g.sliders.length === 1 && g.sliders[0].item.id === "brightnessSlider" && g.audioDevices.length === 0 ? m.labels.display : m.labels.audio;
        const innerY = y + pad + m.sectionHeaderHeight;
        const devRowH = Math.max(m.iconBoxSize + 4, Math.round(m.tileHeight * 0.8));
        const placed = placeStackedRows(slots, mediaEntries, pad, innerY, m.width - pad * 2, entry => isSliderId(entry.item.id) ? m.smallRowHeight : devRowH, gGap, m, entry => ({
            small: isSliderId(entry.item.id),
            compact: false,
            bare: !isSliderId(entry.item.id)
        }), true);
        const cardH = (placed.bottom + pad) - y;
        frames.push(makeFrame("paper_media", "notebookSection", 0, y, m.width, cardH, m.cardRadius, {
            label: sectionLabel,
            labelY: y + Math.max(4, Math.round(pad * 0.65)),
            labelHeight: m.sectionHeaderHeight,
            dividers: placed.dividers,
            seed: 23
        }));
        y += cardH + sectionGap;
    }

    // 4-up compact square ink-stamp chips for quick toggles.
    if (g.toggles.length > 0) {
        const perRow = m.width >= 260 ? Math.min(4, g.toggles.length) : Math.min(2, g.toggles.length);
        const chipW = (m.width - m.gap * (perRow - 1)) / perRow;
        const chipH = Math.max(m.iconBoxSize + 8, Math.round(m.tileHeight * 0.88));
        for (let i = 0; i < g.toggles.length; i++) {
            const colIdx = i % perRow;
            const rowIdx = Math.floor(i / perRow);
            const rowStart = rowIdx * perRow;
            const rowCount = Math.min(perRow, g.toggles.length - rowStart);
            const actualW = rowCount < perRow ? (m.width - m.gap * (rowCount - 1)) / rowCount : chipW;
            slots[g.toggles[i].index] = makeSlot(colIdx * (actualW + m.gap), y + rowIdx * (chipH + m.gap), actualW, chipH, m, {
                small: false,
                compact: true,
                bare: false
            });
        }
        const totalRows = Math.ceil(g.toggles.length / perRow);
        y += totalRows * chipH + (totalRows - 1) * m.gap + sectionGap;
    }

    // System ledger (battery + extras).
    const systemEntries = (g.battery ? [g.battery] : []).concat(g.extras);
    if (systemEntries.length > 0) {
        const rowH = Math.max(m.iconBoxSize + 6, Math.round(m.tileHeight * 0.84));
        const hasStandalone = systemEntries.some(e => FULL_WIDTH_EXTRA_IDS.indexOf(e.item.id) >= 0);
        if (!hasStandalone) {
            const innerY = y + pad + m.sectionHeaderHeight;
            const placed = placeStackedRows(slots, systemEntries, pad, innerY, m.width - pad * 2, rowH, gGap, m, {
                small: false,
                compact: false,
                bare: true
            }, true);
            const cardH = (placed.bottom + pad) - y;
            frames.push(makeFrame("paper_system", "notebookSection", 0, y, m.width, cardH, m.cardRadius, {
                label: m.labels.system,
                labelY: y + Math.max(4, Math.round(pad * 0.65)),
                labelHeight: m.sectionHeaderHeight,
                dividers: placed.dividers,
                seed: 31
            }));
            y += cardH + sectionGap;
        } else {
            y = placePairGrid(slots, systemEntries, 0, y, m.width, rowH, m.gap, m, {
                small: false,
                compact: false,
                bare: false
            }) + sectionGap;
        }
    }

    // Ruled stamp footer strip.
    if (g.actions.length > 0) {
        const actions = orderByIds(g.actions, ["edit", "lock", "power", "settings"]);
        const footPad = Math.max(6, Math.round(m.innerGap));
        const btnSize = Math.min(m.iconBoxSize, Math.max(32, Math.round(m.smallRowHeight)));
        const footH = btnSize + footPad * 2;
        frames.push(makeFrame("paper_footer", "notebookFooter", 0, y, m.width, footH, 0, {
            dividers: [hDivider(0, y, m.width)],
            seed: 53
        }));
        const slotW = (m.width - m.gap * (actions.length - 1)) / actions.length;
        for (let i = 0; i < actions.length; i++) {
            const cx = i * (slotW + m.gap) + (slotW - btnSize) / 2;
            slots[actions[i].index] = makeSlot(cx, y + footPad, btnSize, btnSize, m, {
                small: true,
                compact: true,
                bare: false
            });
        }
        y += footH + m.gap;
    }

    return {
        slots: slots,
        frames: frames,
        totalHeight: Math.max(0, y > 0 ? y - m.gap : 0)
    };
}

function mirrorLayout(result, width) {
    const slots = result.slots.map(slot => {
        if (!slot)
            return null;
        return Object.assign({}, slot, {
            x: Math.round(width - slot.x - slot.w)
        });
    });
    const frames = result.frames.map(frame => {
        const dividers = (frame.dividers || []).map(div => div.orientation === "v" ? Object.assign({}, div, {
                x: Math.round(width - div.x)
            }) : Object.assign({}, div, {
                x: Math.round(width - div.x - div.w)
            }));
        return Object.assign({}, frame, {
            x: Math.round(width - frame.x - frame.w),
            dividers: dividers
        });
    });
    return {
        slots: slots,
        frames: frames,
        totalHeight: result.totalHeight
    };
}

function buildStyleLayout(style, items, metrics) {
    const m = normalizeMetrics(metrics);
    const list = Array.isArray(items) ? items : [];
    const groups = categorize(list);
    let built;
    switch (style) {
    case "tahoe":
        built = buildTahoeLayout(list, groups, m);
        break;
    case "adwaita":
        built = buildAdwaitaLayout(list, groups, m);
        break;
    case "paper":
        built = buildPaperLayout(list, groups, m);
        break;
    default:
        return null;
    }
    if (m.mirror)
        built = mirrorLayout(built, m.width);
    const pitchY = Math.max(1, m.tileHeight + m.gap);
    return {
        style: style,
        slots: built.slots,
        frames: built.frames,
        totalHeight: built.totalHeight,
        rows: built.totalHeight > 0 ? Math.ceil((built.totalHeight + m.gap) / pitchY) : 0,
        columns: m.columns,
        width: m.width,
        colW: m.colW,
        rowUnit: m.tileHeight,
        gap: m.gap,
        step: 0.5,
        mirror: m.mirror
    };
}

// Pushes the detail-band cut below any straddling slot or frame so cards are never sliced open.
function insertBand(layout, index, extent) {
    if (!layout || extent <= 0)
        return layout;
    const slots = layout.slots || [];
    const frames = layout.frames || [];
    const anchor = slots[index] || null;
    let cut = anchor ? anchor.y + anchor.h : layout.totalHeight;
    for (let moved = true; moved && anchor; ) {
        moved = false;
        for (let i = 0; i < slots.length; i++) {
            const slot = slots[i];
            if (!slot || slot.y >= cut || slot.y + slot.h <= cut)
                continue;
            cut = slot.y + slot.h;
            moved = true;
        }
        for (let i = 0; i < frames.length; i++) {
            const frame = frames[i];
            if (!frame || frame.kind === "rule" || frame.y >= cut || frame.y + frame.h <= cut)
                continue;
            cut = frame.y + frame.h;
            moved = true;
        }
    }
    const shiftedSlots = slots.map(slot => slot && slot.y >= cut ? Object.assign({}, slot, {
            y: slot.y + extent
        }) : slot);
    const shiftedFrames = frames.map(frame => {
        if (!frame || frame.y < cut)
            return frame;
        return Object.assign({}, frame, {
            y: frame.y + extent,
            labelY: frame.labelY + extent,
            dividers: (frame.dividers || []).map(div => Object.assign({}, div, {
                    y: div.y + extent
                }))
        });
    });
    const below = slots.some(slot => slot && slot.y >= cut) || frames.some(frame => frame && frame.y >= cut);
    return Object.assign({}, layout, {
        slots: shiftedSlots,
        frames: shiftedFrames,
        bandY: cut,
        bandExtent: extent,
        totalHeight: (below ? layout.totalHeight : cut) + extent
    });
}

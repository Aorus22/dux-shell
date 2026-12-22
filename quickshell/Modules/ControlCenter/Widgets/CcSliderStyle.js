.pragma library
.import "../../../DCommon/Common/Contrast.js" as Contrast

function compositeColor(fg, bg) {
    if (!fg || fg.r === undefined)
        return bg;
    if (!bg || bg.r === undefined)
        return fg;
    const a = Math.max(0, Math.min(1, fg.a));
    return Qt.rgba(fg.r * a + bg.r * (1 - a), fg.g * a + bg.g * (1 - a), fg.b * a + bg.b * (1 - a), 1);
}

function contrastOn(fg, bg, darkInk, lightInk, target) {
    const surface = compositeColor(fg, bg);
    const goal = target === undefined ? 4.5 : target;
    return Contrast.readableOn(surface, [darkInk, lightInk, "#000000", "#ffffff"], goal);
}

function mixColors(c1, c2, amount) {
    return Contrast.mix(c1, c2, Math.max(0, Math.min(1, amount)));
}

function clampedExtent(available, preferred, minSize, maxSize) {
    const safeMin = Math.max(0, minSize);
    const safeMax = Math.max(safeMin, maxSize);
    const cap = Math.max(safeMin, Math.min(safeMax, available));
    return Math.max(safeMin, Math.min(cap, preferred));
}

function tahoeCapsuleHeight(availableHeight, availableWidth, tall, vertical, minH, maxH, tallCap) {
    if (!tall)
        return clampedExtent(availableHeight, maxH, minH, maxH);
    const axis = vertical ? availableWidth : availableHeight;
    return clampedExtent(axis, tallCap, minH, tallCap);
}

function tahoeIconSize(capsuleHeight, minIcon, maxIcon) {
    return Math.round(clampedExtent(capsuleHeight, capsuleHeight * 0.54, minIcon, maxIcon));
}

function paperTrackHeight(available, minH, maxH) {
    return Math.round(clampedExtent(available, available * 0.34, minH, maxH));
}

function paperHandleHeight(available, trackHeight, minH, maxH) {
    return Math.round(clampedExtent(available, trackHeight + 10, minH, maxH));
}

function referenceTickValue(minimum, maximum, threshold) {
    return maximum > threshold && minimum < threshold ? threshold : -1;
}

function showPaperReadout(isPaper, tall, width, minWidth) {
    return !!isPaper && !tall && width >= minWidth;
}

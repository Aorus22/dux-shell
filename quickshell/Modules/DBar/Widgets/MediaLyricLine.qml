import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import "../../DDash/Media/LyricsModel.js" as LyricsModel

Item {
    id: root

    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    required property var controller
    property alias font: measure.font
    property color color: Theme.surfaceText
    property bool live: true
    // Fills each character across its sung time instead of at once, like the dash's smooth highlight.
    property bool sweep: false

    readonly property int revision: controller.wordRevision
    readonly property string fontKey: measure.font.family + "/" + measure.font.pixelSize + "/" + measure.font.weight
    property string pageKey: ""
    property string layoutKey: ""
    property var pages: []
    property var spans: []
    property var pageSegments: []
    property bool snapping: false
    property real shift: 0

    clip: true

    onRevisionChanged: place()
    onVisibleChanged: place()
    onWidthChanged: place()
    onFontKeyChanged: place()
    onLiveChanged: place()
    onSweepChanged: place()
    Component.onCompleted: place()

    // The same clock the dash panel uses: the fill edge follows the song position every
    // frame, so the bar sweeps each syllable exactly like the panel does.
    FrameAnimation {
        id: clock

        running: root.visible && root.live && root.controller.playing
        onTriggered: root.place()
    }

    function flat(value) {
        return value.replace(/\s*\n\s*/g, " ");
    }

    function widthOf(value) {
        measure.text = value.replace(/\s+$/, "");
        return measure.implicitWidth;
    }

    // Cue spans in text order; a line without word cues gets one span per character so the
    // highlight still sweeps, instead of the whole line lighting up at once.
    function buildSpans(text, part) {
        const cues = LyricsModel.cueSpans(part);
        let total = 0;
        for (let i = 0; i < cues.length; i++)
            total += cues[i].end - cues[i].start;
        if (cues.length > 0 && total === text.length && part.e > part.t)
            return cues;
        const timed = Number.isFinite(part.e) && part.e > part.t;
        const span = timed ? (part.e - part.t) / Math.max(1, text.length) : 0;
        const even = [];
        for (let i = 0; i < text.length; i++) {
            even.push({
                start: i,
                end: i + 1,
                t: timed ? part.t + i * span : part.t,
                e: timed ? part.t + (i + 1) * span : part.e
            });
        }
        return even;
    }

    function paginateText(text) {
        const result = [];
        let start = 0;
        let current = "";
        for (let i = 0; i < text.length; i++) {
            const candidate = current + text[i];
            if (current !== "" && widthOf(candidate) > width) {
                let cut = i;
                const space = current.lastIndexOf(" ");
                if (space > 0)
                    cut = start + space + 1;
                result.push({
                    first: start,
                    last: cut - 1,
                    text: text.slice(start, cut)
                });
                start = cut;
                current = text.slice(start, i + 1);
            } else {
                current = candidate;
            }
        }
        if (current !== "") {
            result.push({
                first: start,
                last: text.length - 1,
                text: current
            });
        }
        return result.length > 0 ? result : [{
                first: 0,
                last: 0,
                text: ""
            }];
    }

    // Pixel stretch of every cue inside one page, measured once per page.
    function segmentsFor(page) {
        const segments = [];
        for (let i = 0; i < spans.length; i++) {
            const span = spans[i];
            const from = Math.max(span.start, page.first);
            const to = Math.min(span.end, page.last + 1);
            if (from >= to)
                continue;
            const length = Math.max(1, span.end - span.start);
            const duration = Number.isFinite(span.e) ? span.e - span.t : 0;
            segments.push({
                x0: widthOf(page.text.slice(0, from - page.first)),
                x1: widthOf(page.text.slice(0, to - page.first)),
                t: span.t + duration * (from - span.start) / length,
                e: span.t + duration * (to - span.start) / length
            });
        }
        return segments;
    }

    function pageFor(at) {
        let position = 0;
        for (let i = 0; i < spans.length; i++) {
            const span = spans[i];
            if (span.t > at)
                continue;
            const progress = span.e > span.t ? Math.max(0, Math.min(1, (at - span.t) / (span.e - span.t))) : 1;
            position = span.start + (span.end - span.start) * progress;
        }
        for (let i = 0; i < pages.length; i++) {
            if (position <= pages[i].last)
                return i;
        }
        return pages.length - 1;
    }

    function fillAt(pageIndex, at) {
        const segments = pageSegments[pageIndex] ?? [];
        let edge = 0;
        for (let i = 0; i < segments.length; i++) {
            const segment = segments[i];
            if (segment.t > at)
                continue;
            const progress = segment.e > segment.t ? Math.max(0, Math.min(1, (at - segment.t) / (segment.e - segment.t))) : 1;
            edge = Math.max(edge, segment.x0 + (segment.x1 - segment.x0) * progress);
        }
        return edge;
    }

    function place() {
        const parts = visible ? (controller.lines[controller.activeIndex]?.parts ?? []) : [];
        const at = controller.shownTime();
        const part = parts.find(candidate => !candidate.background && at >= candidate.t && at < candidate.e) ?? parts.find(candidate => !candidate.background) ?? parts[0] ?? null;
        if (!part) {
            clearLine();
            return;
        }
        const text = flat(part.x || "");
        // The text itself is part of the key: romanisation can replace the line after the
        // layout was built, and a stale layout would keep showing the original script.
        const key = controller.activeIndex + "/" + part.t + "/" + part.voice + "/" + width + "/" + fontKey + "/" + text.length + "/" + text.slice(0, 24);
        if (key !== layoutKey) {
            layoutKey = key;
            spans = buildSpans(text, part);
            pages = paginateText(text);
            pageSegments = [];
            for (let i = 0; i < pages.length; i++)
                pageSegments.push(segmentsFor(pages[i]));
        }
        const pageIndex = pageFor(at);
        const page = pages[pageIndex] ?? pages[0];
        if (!page) {
            clearLine();
            return;
        }
        turnTo(controller.activeIndex + "/" + page.first + "/" + part.t, page.text, fillAt(pageIndex, at));
    }

    function turnTo(key, text, sung) {
        if (key === pageKey) {
            snapping = true;
            current.fill = sung;
            snapping = false;
            return;
        }
        pageKey = key;
        slide.stop();
        const animate = live && !SettingsData.reduceMotion && current.text !== "";
        outgoing.text = animate ? current.text : "";
        outgoing.fill = current.fill;
        snap(text, sung);
        placeMarquee(text);
        shift = animate ? 1 : 0;
        if (animate)
            slide.start();
    }

    function clearLine() {
        slide.stop();
        marquee.stop();
        current.scrollX = 0;
        layoutKey = "";
        pageKey = "";
        pages = [];
        spans = [];
        pageSegments = [];
        outgoing.text = "";
        snap("", 0);
        shift = 0;
    }

    function placeMarquee(text) {
        marquee.stop();
        current.scrollX = 0;
        const overflow = widthOf(text) - width;
        if (overflow <= 2 || !live || SettingsData.reduceMotion)
            return;
        marqueeOut.to = -overflow;
        marqueeOut.duration = Math.max(700, Math.min(3200, overflow * 12));
        marquee.start();
    }

    function snap(text, sung) {
        snapping = true;
        current.text = text;
        current.fill = sung;
        snapping = false;
    }

    NumberAnimation {
        id: slide

        target: root
        property: "shift"
        to: 0
        duration: Theme.mediumDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.emphasizedDecel
        onFinished: outgoing.text = ""
    }

    SequentialAnimation {
        id: marquee

        loops: 1

        PauseAnimation {
            duration: 250
        }
        NumberAnimation {
            id: marqueeOut
            target: current
            property: "scrollX"
            from: 0
            easing.type: Easing.InOutSine
        }
    }

    StyledText {
        id: measure
        visible: false
        wrapMode: Text.NoWrap
        elide: Text.ElideNone
    }

    component Face: Item {
        id: face
        property string text: ""
        property real fill: 0
        property real scrollX: 0

        x: scrollX
        width: root.width
        height: root.height

        StyledText {
            id: dim
            anchors.verticalCenter: parent.verticalCenter
            text: face.text
            font: measure.font
            color: Theme.withAlpha(root.color, Theme.pendingOpacity)
            wrapMode: Text.NoWrap
            elide: Text.ElideNone
            Accessible.name: face.text
        }

        Item {
            width: face.fill
            height: parent.height
            clip: true

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: face.text
                font: measure.font
                color: root.color
                wrapMode: Text.NoWrap
                elide: Text.ElideNone
                Accessible.ignored: true
            }
        }
    }

    Face {
        id: outgoing
        y: (root.shift - 1) * root.height
        opacity: root.shift
        visible: text !== ""
    }

    Face {
        id: current
        y: root.shift * root.height
        opacity: 1 - root.shift
    }
}
